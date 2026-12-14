/**
 * test_quiet_hours.js
 *
 * Automated verification test for Quiet Hours logic in Cloud Functions.
 *
 * Verifies:
 * 1. Timezone: Europe/Istanbul (UTC+3) calculation.
 * 2. Midnight-crossing interval: start=23, end=7 (23:00 to 07:00).
 * 3. Exact decision output for hours 22, 23, 3, 7, and 8.
 * 4. Safety exemptions: notifGasHigh, notifSafetyLock, gasHigh, safetyLock
 *    must bypass quiet hours and ALWAYS send.
 */

"use strict";

const assert = require("assert");
const {
  getIstanbulHour,
  isQuietHour,
  isSafetyCriticalEvent,
  evaluateQuietHours,
} = require("./quiet_hours.js");

console.log("================================================================================");
console.log("          QUIET HOURS VERIFICATION TEST (Europe/Istanbul Timezone)              ");
console.log("================================================================================\n");

// -----------------------------------------------------------------------------
// 1. Verify Timezone calculation: Europe/Istanbul is UTC+3
// -----------------------------------------------------------------------------
console.log("--- 1. Timezone Conversion (UTC -> Europe/Istanbul UTC+3) ---");
const tzChecks = [
  { utcHour: 19, expectedIst: 22 }, // 19:00 UTC -> 22:00 Istanbul
  { utcHour: 20, expectedIst: 23 }, // 20:00 UTC -> 23:00 Istanbul
  { utcHour: 21, expectedIst: 0  }, // 21:00 UTC -> 00:00 Istanbul (midnight)
  { utcHour: 0,  expectedIst: 3  }, // 00:00 UTC -> 03:00 Istanbul
  { utcHour: 4,  expectedIst: 7  }, // 04:00 UTC -> 07:00 Istanbul
  { utcHour: 5,  expectedIst: 8  }, // 05:00 UTC -> 08:00 Istanbul
];

tzChecks.forEach(({ utcHour, expectedIst }) => {
  const d = new Date(Date.UTC(2026, 10, 21, utcHour, 0, 0));
  const ist = getIstanbulHour(d);
  console.log(`[PASS] UTC ${String(utcHour).padStart(2, "0")}:00 -> Istanbul ${String(ist).padStart(2, "0")}:00 (Expected: ${String(expectedIst).padStart(2, "0")}:00)`);
  assert.strictEqual(ist, expectedIst, `Mismatch for UTC hour ${utcHour}`);
});

// -----------------------------------------------------------------------------
// 2. Specific Hour Decisions for 22, 23, 3, 7, 8 (Window: 23:00 -> 07:00)
// -----------------------------------------------------------------------------
console.log("\n--- 2. Hour Decisions for 22, 23, 3, 7, 8 (Quiet Window: 23:00 - 07:00) ---");
const start = 23;
const end = 7;
const testHours = [
  {
    hour: 22,
    expectedQuiet: false,
    expectedAction: "SEND (Allowed)",
    desc: "22:00 - 1 hour before quiet hours start",
  },
  {
    hour: 23,
    expectedQuiet: true,
    expectedAction: "MUTE (Silenced)",
    desc: "23:00 - Exact start of quiet hours",
  },
  {
    hour: 3,
    expectedQuiet: true,
    expectedAction: "MUTE (Silenced)",
    desc: "03:00 - Deep night across midnight",
  },
  {
    hour: 7,
    expectedQuiet: false,
    expectedAction: "SEND (Allowed)",
    desc: "07:00 - Exact end boundary (wake time)",
  },
  {
    hour: 8,
    expectedQuiet: false,
    expectedAction: "SEND (Allowed)",
    desc: "08:00 - Morning, well outside quiet hours",
  },
];

console.log("┌──────┬──────────────┬──────────────┬────────────────────────┬──────────────────────────────────────────┐");
console.log("│ Hour │ isQuietHour? │ Standard Evt │ Critical Evt (Gas/Lock)│ Context / Description                    │");
console.log("├──────┼──────────────┼──────────────┼────────────────────────┼──────────────────────────────────────────┤");

testHours.forEach(({ hour, expectedQuiet, desc }) => {
  const quiet = isQuietHour(hour, start, end);
  assert.strictEqual(quiet, expectedQuiet, `isQuietHour failed for hour ${hour}`);

  // Standard non-critical event decision (e.g., tempHigh)
  const stdEval = evaluateQuietHours("tempHigh", hour, start, end, true);
  assert.strictEqual(stdEval.shouldSend, !expectedQuiet, `stdEval failed for hour ${hour}`);

  // Safety-critical event decision (e.g., gasHigh)
  const critEval = evaluateQuietHours("gasHigh", hour, start, end, true);
  assert.strictEqual(critEval.shouldSend, true, `critEval should ALWAYS be true for hour ${hour}`);

  const hStr = `${String(hour).padStart(2, "0")}:00`.padEnd(4);
  const qStr = (quiet ? "YES (Quiet) " : "NO (Awake)  ").padEnd(12);
  const stdActionStr = (stdEval.shouldSend ? "SEND ✓      " : "SILENCED ✕  ").padEnd(12);
  const critActionStr = (critEval.shouldSend ? "SEND (Bypass) ✓       " : "SILENCED ✕            ").padEnd(22);
  const dStr = desc.padEnd(40);

  console.log(`│ ${hStr} │ ${qStr} │ ${stdActionStr} │ ${critActionStr} │ ${dStr} │`);
});
console.log("└──────┴──────────────┴──────────────┴────────────────────────┴──────────────────────────────────────────┘");

// -----------------------------------------------------------------------------
// 3. Safety-Critical Exemption Verification
// -----------------------------------------------------------------------------
console.log("\n--- 3. Safety-Critical Events Exemption (Must NEVER be silenced) ---");
const criticalEvents = ["gasHigh", "safetyLock", "notifGasHigh", "notifSafetyLock"];
const regularEvents = ["tempHigh", "tempLow", "humidityHigh", "humidityLow", "deviceOffline", "deviceOnline"];

criticalEvents.forEach((ev) => {
  const isCrit = isSafetyCriticalEvent(ev);
  assert.strictEqual(isCrit, true);

  // Test at 03:00 (Quiet hours active)
  const evalAtNight = evaluateQuietHours(ev, 3, start, end, true);
  console.log(`[PASS] Critical event [${ev}] at 03:00: shouldSend=${evalAtNight.shouldSend} | Reason: "${evalAtNight.reason}"`);
  assert.strictEqual(evalAtNight.shouldSend, true);
});

console.log("\n--- 4. Regular Events Behavior during Quiet Hours ---");
regularEvents.forEach((ev) => {
  const isCrit = isSafetyCriticalEvent(ev);
  assert.strictEqual(isCrit, false);

  // At 03:00 (Quiet hour) -> must be silenced
  const evalAtNight = evaluateQuietHours(ev, 3, start, end, true);
  assert.strictEqual(evalAtNight.shouldSend, false);

  // At 22:00 (Outside quiet hours) -> must be sent
  const evalAtDay = evaluateQuietHours(ev, 22, start, end, true);
  assert.strictEqual(evalAtDay.shouldSend, true);

  console.log(`[PASS] Regular event  [${ev}]: Silenced at 03:00 (shouldSend=false) & Allowed at 22:00 (shouldSend=true)`);
});

console.log("\n================================================================================");
console.log("                  ALL QUIET HOURS TESTS PASSED (100% OK)                         ");
console.log("================================================================================\n");
