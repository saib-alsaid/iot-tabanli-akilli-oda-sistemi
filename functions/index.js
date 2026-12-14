/**
 * Cloud Functions for IoT Tabanlı Akıllı Oda İklim Kontrol Sistemi
 * Runtime: Node 20
 * SDK: firebase-functions v2 + firebase-admin
 */

const { onValueCreated } = require("firebase-functions/v2/database");
const { onSchedule } = require("firebase-functions/v2/scheduler");
const { logger } = require("firebase-functions");
const admin = require("firebase-admin");

admin.initializeApp();
const db = admin.database();

// Event types and their localized messages
const EVENT_MESSAGES = {
  tempHigh: {
    title: "⚠️ Yüksek Sıcaklık Uyarısı",
    body: (val) => `Oda sıcaklığı ${val}°C ile maksimum eşiği aştı! Fan devreye girdi.`,
  },
  tempLow: {
    title: "❄️ Düşük Sıcaklık Uyarısı",
    body: (val) => `Oda sıcaklığı ${val}°C ile minimum eşiğin altına düştü! Isıtıcı devrede.`,
  },
  humidityHigh: {
    title: "💧 Yüksek Nem Uyarısı",
    body: (val) => `Oda nem oranı %${val} seviyesine ulaştı. Havalandırma önerilir.`,
  },
  humidityLow: {
    title: "🏜️ Düşük Nem Uyarısı",
    body: (val) => `Oda nem oranı %${val} seviyesine düştü. Ortam çok kuru.`,
  },
  gasHigh: {
    title: "🚨 Hava Kalitesi Uyarısı",
    body: (val) => `Hava kalitesi indeksi ${val}/100 seviyesinde! Gaz/koku algılandı.`,
  },
  deviceOffline: {
    title: "📡 Cihaz Çevrimdışı",
    body: () => "Akıllı oda kontrol cihazı ile bağlantı kesildi. Lütfen donanımı kontrol edin.",
  },
  deviceOnline: {
    title: "✅ Cihaz Çevrimiçi",
    body: () => "Akıllı oda kontrol cihazı yeniden bağlandı ve veri aktarıyor.",
  },
  safetyLock: {
    title: "🔒 Güvenlik Kilidi Devrede",
    body: (val) => `Isıtıcı maksimum çalışma süresini (${val} dk) aştı. Güvenlik için kapatıldı.`,
  },
  test: {
    title: "🧪 Akıllı Oda Bildirim Testi",
    body: () => "FCM bildirim sistemi başarıyla çalışıyor! Uygulama kapalıyken de bildirim alabilirsiniz.",
  },
};

const {
  getIstanbulHour,
  isQuietHour,
  isSafetyCriticalEvent,
  evaluateQuietHours,
} = require("./quiet_hours.js");

/**
 * Triggered on new event created: smart_room/{ownerUid}/events/{eventId}
 */
exports.onEventCreated = onValueCreated(
  {
    ref: "/smart_room/{ownerUid}/events/{eventId}",
    instance: "iot-tabanli-akilli-oda-sistemi-default-rtdb",
  },
  async (event) => {
    const ownerUid = event.params.ownerUid;
    const eventId = event.params.eventId;
    const data = event.data.val();

    if (!data) return;

    const eventType = data.type || "test";
    const eventValue = data.value !== undefined ? data.value : "";
    const eventTs = data.ts || Date.now();

    logger.info(`New event [${eventType}] for user [${ownerUid}], id: ${eventId}`);

    try {
      // 1. Fetch user's settings and alert state
      const [settingsSnap, alertStateSnap, tokensSnap] = await Promise.all([
        db.ref(`smart_room/${ownerUid}/settings`).once("value"),
        db.ref(`smart_room/${ownerUid}/alertState`).once("value"),
        db.ref(`users/${ownerUid}/fcmTokens`).once("value"),
      ]);

      const settings = settingsSnap.val() || {};
      const alertState = alertStateSnap.val() || {};
      const tokensMap = tokensSnap.val() || {};
      const tokens = Object.keys(tokensMap);

      if (tokens.length === 0) {
        logger.info(`No registered FCM tokens found for user ${ownerUid}`);
        return;
      }

      // 2. Check per-type notification toggle (bypassed for test events)
      if (eventType !== "test") {
        const typeToggleMap = {
          tempHigh: "notifTempHigh",
          tempLow: "notifTempLow",
          humidityHigh: "notifHumidityHigh",
          humidityLow: "notifHumidityLow",
          gasHigh: "notifGasHigh",
          deviceOffline: "notifDeviceOffline",
          deviceOnline: "notifDeviceOnline",
          safetyLock: "notifSafetyLock",
        };

        const toggleKey = typeToggleMap[eventType];
        if (toggleKey && settings[toggleKey] === false) {
          logger.info(`Event [${eventType}] skipped because [${toggleKey}] is disabled by user`);
          return;
        }

        // 3. Cooldown check (default 15 minutes unless test)
        const cooldownMinutes = settings.notificationCooldownMinutes || 15;
        const lastNotifTs = alertState.lastNotif?.[eventType];
        if (lastNotifTs && Date.now() - lastNotifTs < cooldownMinutes * 60 * 1000) {
          logger.info(`Event [${eventType}] skipped due to cooldown (${cooldownMinutes} min)`);
          return;
        }

        // 4. Quiet hours check (Europe/Istanbul timezone)
        if (settings.quietHoursEnabled) {
          const currentHour = getIstanbulHour();
          const start = settings.quietHoursStart ?? 23;
          const end = settings.quietHoursEnd ?? 7;
          const evaluation = evaluateQuietHours(
            eventType,
            currentHour,
            start,
            end,
            true
          );

          logger.info(
            `Quiet hours evaluation for event [${eventType}] at Istanbul hour ${currentHour} (window ${start}:00-${end}:00): shouldSend=${evaluation.shouldSend} (${evaluation.reason})`
          );

          if (!evaluation.shouldSend) {
            logger.info(
              `Event [${eventType}] skipped due to quiet hours (${start}:00 - ${end}:00 Europe/Istanbul, current: ${currentHour}:00)`
            );
            return;
          }
        }
      }

      // 4. Build notification payload
      const msgDef = EVENT_MESSAGES[eventType] || {
        title: "📢 Akıllı Oda Bildirimi",
        body: (v) => data.message || `Olay: ${eventType} (${v})`,
      };

      const title = msgDef.title;
      const body = typeof msgDef.body === "function" ? msgDef.body(eventValue) : msgDef.body;

      const payload = {
        notification: {
          title: title,
          body: body,
        },
        data: {
          type: eventType,
          value: String(eventValue),
          timestamp: String(eventTs),
          click_action: "FLUTTER_NOTIFICATION_CLICK",
        },
        android: {
          priority: "high",
          notification: {
            channelId: "alerts",
            priority: "high",
            defaultSound: true,
            color: "#00E5FF",
          },
        },
      };

      // 5. Send multicast to all owner devices
      const response = await admin.messaging().sendEachForMulticast({
        tokens: tokens,
        ...payload,
      });

      logger.info(
        `FCM sent: ${response.successCount} success, ${response.failureCount} failure`
      );

      // 6. Clean up invalid/expired tokens
      const tokensToRemove = [];
      response.responses.forEach((resp, idx) => {
        if (!resp.success) {
          const err = resp.error;
          if (
            err &&
            (err.code === "messaging/invalid-registration-token" ||
              err.code === "messaging/registration-token-not-registered")
          ) {
            tokensToRemove.push(tokens[idx]);
          }
        }
      });

      if (tokensToRemove.length > 0) {
        const updates = {};
        tokensToRemove.forEach((t) => {
          updates[`users/${ownerUid}/fcmTokens/${t}`] = null;
        });
        await db.ref().update(updates);
        logger.info(`Removed ${tokensToRemove.length} stale FCM tokens`);
      }

      // 7. Update alertState with timestamp
      await db.ref(`smart_room/${ownerUid}/alertState/lastNotif/${eventType}`).set(Date.now());
    } catch (err) {
      logger.error("Error processing event notification:", err);
    }
  }
);

/**
 * Scheduled check running every 1 minute.
 * Checks sensors/timestamp age against offlineTimeoutSeconds.
 * Sends deviceOffline / deviceOnline events.
 */
exports.checkDeviceStatus = onSchedule(
  {
    schedule: "every 1 minutes",
    timeZone: "UTC",
    retryConfig: { maxRetryAttempts: 1 },
  },
  async () => {
    logger.info("Running device status check cron...");

    try {
      const usersSnap = await db.ref("users").once("value");
      const users = usersSnap.val() || {};

      for (const uid of Object.keys(users)) {
        // Only inspect users with registered FCM tokens
        if (!users[uid].fcmTokens) continue;

        const [sensorSnap, settingsSnap, alertStateSnap] = await Promise.all([
          db.ref(`smart_room/${uid}/sensors`).once("value"),
          db.ref(`smart_room/${uid}/settings`).once("value"),
          db.ref(`smart_room/${uid}/alertState`).once("value"),
        ]);

        const sensors = sensorSnap.val();
        if (!sensors || !sensors.timestamp) continue;

        const settings = settingsSnap.val() || {};
        const alertState = alertStateSnap.val() || {};
        const timeoutSec = settings.offlineTimeoutSeconds || 60;

        const diffSec = Math.floor((Date.now() - sensors.timestamp) / 1000);
        const isOffline = diffSec > timeoutSec;
        const wasOffline = alertState.isOffline === true;

        if (isOffline && !wasOffline) {
          logger.warn(`Device offline for user ${uid} (last seen ${diffSec}s ago)`);
          // Set state first to avoid duplicate notifications
          await db.ref(`smart_room/${uid}/alertState/isOffline`).set(true);
          // Push deviceOffline event
          await db.ref(`smart_room/${uid}/events`).push({
            type: "deviceOffline",
            value: diffSec,
            message: `Cihaz ${diffSec} saniyedir çevrimdışı`,
            ts: Date.now(),
          });
        } else if (!isOffline && wasOffline) {
          logger.info(`Device back online for user ${uid}`);
          await db.ref(`smart_room/${uid}/alertState/isOffline`).set(false);
          await db.ref(`smart_room/${uid}/events`).push({
            type: "deviceOnline",
            value: 0,
            message: "Cihaz tekrar çevrimiçi",
            ts: Date.now(),
          });
        }
      }
    } catch (err) {
      logger.error("Error in checkDeviceStatus:", err);
    }
  }
);

// Export helper functions for automated testing & verification
module.exports.getIstanbulHour = getIstanbulHour;
module.exports.isQuietHour = isQuietHour;
module.exports.isSafetyCriticalEvent = isSafetyCriticalEvent;
module.exports.evaluateQuietHours = evaluateQuietHours;
