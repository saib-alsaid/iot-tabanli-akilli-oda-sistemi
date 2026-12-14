/**
 * quiet_hours.js
 * Quiet Hours utility functions for Cloud Functions.
 *
 * Requirements:
 * 1. Calculate current hour in Europe/Istanbul timezone (UTC+3) instead of UTC.
 * 2. Support intervals crossing midnight (start > end, e.g. 23:00 to 07:00).
 * 3. Exclude safety-critical events (notifGasHigh, notifSafetyLock, gasHigh, safetyLock)
 *    from being silenced during quiet hours.
 */

"use strict";

/**
 * Returns current hour (0-23) in Europe/Istanbul timezone (permanent UTC+3).
 * Accepts an optional date object (useful for testing or historical lookup).
 */
function getIstanbulHour(date = new Date()) {
  const formatter = new Intl.DateTimeFormat("en-US", {
    timeZone: "Europe/Istanbul",
    hour: "numeric",
    hourCycle: "h23",
  });
  return parseInt(formatter.format(date), 10);
}

/**
 * Determines whether a given hour (0-23) falls within quiet hours [start, end).
 * Supports standard intervals (e.g. 13:00 -> 15:00) and midnight-crossing
 * intervals (e.g. start: 23, end: 7 -> 23:00 to 06:59).
 *
 * Boundary condition:
 * - At hour = start (e.g. 23:00), quiet hours ARE active (true).
 * - At hour = end (e.g. 07:00), quiet hours have ENDED (false).
 */
function isQuietHour(hour, start = 23, end = 7) {
  if (start === end) return false;
  return start > end
    ? (hour >= start || hour < end)
    : (hour >= start && hour < end);
}

/**
 * Checks if an event is safety-critical.
 * Gas alarms and heater safety locks must NEVER be muted during quiet hours.
 * Supports both RTDB event types ("gasHigh", "safetyLock") and settings keys
 * ("notifGasHigh", "notifSafetyLock").
 */
function isSafetyCriticalEvent(eventType) {
  return (
    eventType === "gasHigh" ||
    eventType === "safetyLock" ||
    eventType === "notifGasHigh" ||
    eventType === "notifSafetyLock"
  );
}

/**
 * Evaluates whether a notification should be dispatched during quiet hours.
 *
 * @param {string} eventType - The event type (e.g. "tempHigh", "gasHigh", etc.)
 * @param {number} hour - Current hour in 0-23 format
 * @param {number} start - Quiet hours start hour (default 23)
 * @param {number} end - Quiet hours end hour (default 7)
 * @param {boolean} enabled - Whether quiet hours feature is enabled
 * @returns {{ shouldSend: boolean, isQuiet: boolean, isCritical: boolean, reason: string }}
 */
function evaluateQuietHours(eventType, hour, start = 23, end = 7, enabled = false) {
  if (!enabled) {
    return {
      shouldSend: true,
      isQuiet: false,
      isCritical: false,
      reason: "Quiet hours disabled by user settings",
    };
  }

  const isCritical = isSafetyCriticalEvent(eventType);
  if (isCritical) {
    return {
      shouldSend: true,
      isQuiet: isQuietHour(hour, start, end),
      isCritical: true,
      reason: "Safety-critical event bypasses quiet hours",
    };
  }

  const isQuiet = isQuietHour(hour, start, end);
  if (isQuiet) {
    return {
      shouldSend: false,
      isQuiet: true,
      isCritical: false,
      reason: `Silenced: hour ${hour} is within quiet hours [${start}:00-${end}:00)`,
    };
  }

  return {
    shouldSend: true,
    isQuiet: false,
    isCritical: false,
    reason: `Allowed: hour ${hour} is outside quiet hours [${start}:00-${end}:00)`,
  };
}

module.exports = {
  getIstanbulHour,
  isQuietHour,
  isSafetyCriticalEvent,
  evaluateQuietHours,
};
