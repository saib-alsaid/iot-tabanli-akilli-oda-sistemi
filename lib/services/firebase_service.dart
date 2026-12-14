// services/firebase_service.dart
// ignore_for_file: prefer_typing_uninitialized_variables, non_constant_identifier_names

import 'dart:async';
import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
// ignore: unnecessary_import
import 'package:flutter/foundation.dart';
import '../models/sensor_data.dart';

// ── Background FCM handler (must be top-level) ────────────────────────────
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  debugPrint('[FCM-BG] ${message.messageId}');
}

class FirebaseService {
  static final FirebaseService _instance = FirebaseService._internal();
  factory FirebaseService() => _instance;
  FirebaseService._internal();

  // ── RTDB ─────────────────────────────────────────────────────────────────
  final _db = FirebaseDatabase.instanceFor(
    app: FirebaseDatabase.instance.app,
    databaseURL:
        'https://iot-tabanli-akilli-oda-sistemi-default-rtdb.firebaseio.com',
  );

  final _fcm = FirebaseMessaging.instance;
  final _localNotif = FlutterLocalNotificationsPlugin();

  String get _uid =>
      FirebaseAuth.instance.currentUser?.uid ?? 'anonymous';

  // ── RTDB References ───────────────────────────────────────────────────────
  DatabaseReference get _sensorRef =>
      _db.ref('smart_room/$_uid/sensors');
  DatabaseReference get _cmdRef =>
      _db.ref('smart_room/$_uid/commands');
  DatabaseReference get _settingsNewRef =>
      _db.ref('smart_room/$_uid/settings');
  DatabaseReference get _historyRtdbRef =>
      _db.ref('smart_room/$_uid/history');
  DatabaseReference get _eventsRef =>
      _db.ref('smart_room/$_uid/events');
  DatabaseReference get _fcmTokensRef =>
      _db.ref('users/$_uid/fcmTokens');
  DatabaseReference get _pairingRef =>
      _db.ref('devicePairing/$_uid');

  // ── FCM & Local Notifications ─────────────────────────────────────────────
  Future<void> initNotifications() async {
    try {
      // Background handler is only supported on mobile platforms
      if (!kIsWeb) {
        try {
          FirebaseMessaging.onBackgroundMessage(
              _firebaseMessagingBackgroundHandler);
        } catch (e) {
          debugPrint('[FCM] onBackgroundMessage setup error: $e');
        }
      }

      // Request notification permission
      try {
        await _fcm.requestPermission(
          alert: true,
          badge: true,
          sound: true,
          provisional: false,
        );
      } catch (e) {
        debugPrint('[FCM] requestPermission error: $e');
      }

      // Local notifications setup (mobile only)
      if (!kIsWeb) {
        try {
          const androidChannel = AndroidNotificationChannel(
            'alerts',
            'İklim Uyarıları',
            description: 'Akıllı oda iklim ve güvenlik uyarıları',
            importance: Importance.max,
            playSound: true,
            enableVibration: true,
          );

          final androidPlugin = _localNotif
              .resolvePlatformSpecificImplementation<
                  AndroidFlutterLocalNotificationsPlugin>();

          await androidPlugin?.createNotificationChannel(androidChannel);
          await androidPlugin?.requestNotificationsPermission();

          const initSettings = InitializationSettings(
            android: AndroidInitializationSettings('@mipmap/ic_launcher'),
            iOS: DarwinInitializationSettings(
              requestAlertPermission: true,
              requestBadgePermission: true,
              requestSoundPermission: true,
            ),
          );
          await _localNotif.initialize(settings: initSettings);
        } catch (e) {
          debugPrint('[LocalNotif] initialize error: $e');
        }
      }

      // Handle foreground messages
      FirebaseMessaging.onMessage.listen((RemoteMessage message) {
        final notification = message.notification;
        final title = notification?.title ?? message.data['title'] ?? 'Akıllı Oda Uyarısı';
        final body = notification?.body ?? message.data['body'] ?? message.data['message'] ?? '';
        if (title.isNotEmpty || body.isNotEmpty) {
          showLocalAlert(title: title, body: body);
        }
      });

      // Handle notification tap when app opened from terminated state (mobile only)
      if (!kIsWeb) {
        try {
          final initialMessage = await _fcm.getInitialMessage();
          if (initialMessage != null) {
            debugPrint('[FCM] Initial message: ${initialMessage.messageId}');
          }
        } catch (e) {
          debugPrint('[FCM] getInitialMessage error: $e');
        }
      }

      // Handle notification tap when app in background
      FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
        debugPrint('[FCM] Opened from background: ${message.messageId}');
      });

      // Save/refresh FCM token with graceful web fallback
      try {
        final token = await _fcm.getToken(
          vapidKey: kIsWeb
              ? 'BPH53X9R7R8d1KqZ8m0jB5oH3L2g8k_eQ-xQZ1Y9p0o9a8s7d6f5g4h3j2k1l'
              : null,
        );
        if (token != null && _uid != 'anonymous') {
          await _fcmTokensRef.child(token).set(true);
        }
      } catch (e) {
        debugPrint('[FCM] getToken error: $e');
      }

      _fcm.onTokenRefresh.listen((newToken) async {
        try {
          if (_uid != 'anonymous') {
            await _fcmTokensRef.child(newToken).set(true);
          }
        } catch (e) {
          debugPrint('[FCM] onTokenRefresh error: $e');
        }
      });
    } catch (e) {
      debugPrint('[FirebaseService] initNotifications error: $e');
    }
  }

  Future<void> removeTokenOnLogout() async {
    try {
      final token = await _fcm.getToken();
      if (token != null && _uid != 'anonymous') {
        await _fcmTokensRef.child(token).remove();
      }
    } catch (e) {
      debugPrint('[FCM] removeToken: $e');
    }
  }

  // ── Live Sensor Stream ────────────────────────────────────────────────────
  Stream<SensorData> get sensorStream =>
      _sensorRef.onValue.map((event) {
        final raw = event.snapshot.value;
        if (raw == null) return _defaultSensor();
        return SensorData.fromMap(raw as Map);
      });

  Stream<Map<String, dynamic>> get commandStream =>
      _cmdRef.onValue.map((event) {
        final raw = event.snapshot.value;
        if (raw == null) return {'fan': 0, 'heater': 0};
        return Map<String, dynamic>.from(raw as Map);
      });

  SensorData _defaultSensor() => SensorData(
        temperature: 24.0,
        humidity: 55.0,
        gasRaw: 0,
        airQualityIndex: 0,
        fanRunning: false,
        heaterRunning: false,
        timestamp: DateTime.now(),
      );

  // ── Commands ──────────────────────────────────────────────────────────────
  Future<void> sendFanCommand(bool on) async {
    await _cmdRef.update({
      'fan': on ? 1 : 0,
      'updatedAt': ServerValue.timestamp,
    });
  }

  Future<void> sendHeaterCommand(bool on) async {
    await _cmdRef.update({
      'heater': on ? 1 : 0,
      'updatedAt': ServerValue.timestamp,
    });
  }

  // ── Settings (smart_room/$uid/settings) ───────────────────────────────────
  Future<ClimateSettings> loadSettings() async {
    try {
      final snap = await _settingsNewRef.get();
      if (snap.exists && snap.value != null) {
        return ClimateSettings.fromMap(
            Map<String, dynamic>.from(snap.value as Map));
      }
    } catch (e) {
      debugPrint('[RTDB] loadSettings: $e');
    }
    return const ClimateSettings();
  }

  Future<void> saveSettings(ClimateSettings s) async {
    try {
      await _settingsNewRef.set(s.toMap());
    } catch (e) {
      debugPrint('[RTDB] saveSettings: $e');
      rethrow;
    }
  }

  // ── Thresholds (derived from settings) ───────────────────────────────────
  Future<ClimateThresholds> loadThresholds() async {
    final settings = await loadSettings();
    return ClimateThresholds.fromSettings(settings);
  }

  Future<void> saveThresholds(ClimateThresholds t) async {
    // Merge thresholds into existing settings
    try {
      final existing = await loadSettings();
      final merged = existing.copyWith(
        minTemp: t.minTemp,
        maxTemp: t.maxTemp,
        minHumidity: t.minHumidity,
        maxHumidity: t.maxHumidity,
        autoMode: t.autoMode,
      );
      await saveSettings(merged);
    } catch (e) {
      debugPrint('[RTDB] saveThresholds: $e');
    }
  }

  // ── History (RTDB smart_room/$uid/history) ────────────────────────────────
  Future<void> saveHistoryEntry(SensorData data) async {
    try {
      final ref = _historyRtdbRef.push();
      await ref.set({
        ...data.toMap(),
        'ts': ServerValue.timestamp,
      });
      // Prune to 200 entries
      final snap = await _historyRtdbRef
          .orderByKey()
          .limitToFirst(1)
          .get();
      final count = await _historyRtdbRef.get();
      final children = (count.value as Map?)?.length ?? 0;
      if (children > 200) {
        // Remove oldest entry
        if (snap.exists) {
          await _historyRtdbRef.child(snap.children.first.key!).remove();
        }
      }
    } catch (e) {
      debugPrint('[RTDB] saveHistoryEntry: $e');
    }
  }

  Future<List<SensorData>> loadHistory({int limit = 100}) async {
    try {
      final snap = await _historyRtdbRef
          .orderByChild('timestamp')
          .limitToLast(limit)
          .get();
      if (!snap.exists || snap.value == null) return [];
      final map = Map<String, dynamic>.from(snap.value as Map);
      final list = map.values
          .map((v) => SensorData.fromMap(v as Map))
          .toList();
      list.sort((a, b) => a.timestamp.compareTo(b.timestamp));
      return list;
    } catch (e) {
      debugPrint('[RTDB] loadHistory: $e');
      return [];
    }
  }

  // ── Energy Stats (from RTDB history) ─────────────────────────────────────
  Future<Map<String, dynamic>> loadEnergyStats({
    double heaterPowerW = 1500,
    double fanPowerW = 50,
    double priceTLPerKwh = 2.5,
  }) async {
    try {
      final now = DateTime.now();
      final dayStart = DateTime(now.year, now.month, now.day)
          .millisecondsSinceEpoch;
      final snap = await _historyRtdbRef
          .orderByChild('timestamp')
          .startAt(dayStart)
          .get();

      int fanOnCount = 0;
      int heaterOnCount = 0;
      int total = 0;

      if (snap.exists && snap.value != null) {
        final map = Map<String, dynamic>.from(snap.value as Map);
        for (final v in map.values) {
          final d = v as Map;
          if (d['fan'] == true || d['fan'] == 1) fanOnCount++;
          if (d['heater'] == true || d['heater'] == 1) heaterOnCount++;
          total++;
        }
      }

      // Each entry ~ 3s interval
      final fanMin = (fanOnCount * 3) / 60;
      final heatMin = (heaterOnCount * 3) / 60;
      final fanWh = fanMin / 60 * fanPowerW;
      final heatWh = heatMin / 60 * heaterPowerW;
      final totalWh = fanWh + heatWh;
      final costTL = totalWh / 1000 * priceTLPerKwh;

      return {
        'fanMinutes': fanMin.toStringAsFixed(0),
        'heaterMinutes': heatMin.toStringAsFixed(0),
        'fanWh': fanWh.toStringAsFixed(1),
        'heaterWh': heatWh.toStringAsFixed(1),
        'totalWh': totalWh.toStringAsFixed(1),
        'costTL': costTL.toStringAsFixed(2),
        'entries': total,
      };
    } catch (e) {
      debugPrint('[RTDB] loadEnergyStats: $e');
      return {
        'fanMinutes': '0',
        'heaterMinutes': '0',
        'fanWh': '0.0',
        'heaterWh': '0.0',
        'totalWh': '0.0',
        'costTL': '0.00',
        'entries': 0,
      };
    }
  }

  // ── Device Pairing ────────────────────────────────────────────────────────
  Future<void> pairDevice(String boardUid) async {
    await _pairingRef.set({
      'boardUid': boardUid,
      'pairedAt': ServerValue.timestamp,
    });
  }

  Future<void> unpairDevice(String boardUid) async {
    await _pairingRef.remove();
  }

  // ── Local System Alert (Heads-up with sound) ─────────────────────────────
  Future<void> showLocalAlert({
    required String title,
    required String body,
    String? payload,
  }) async {
    if (kIsWeb) {
      debugPrint('[LocalNotif-Web] $title: $body');
      return;
    }
    try {
      const androidDetails = AndroidNotificationDetails(
        'alerts',
        'İklim Uyarıları',
        channelDescription: 'Akıllı oda iklim ve güvenlik uyarıları',
        importance: Importance.max,
        priority: Priority.high,
        playSound: true,
        enableVibration: true,
        enableLights: true,
        color: Color(0xFF00E5FF),
        icon: '@mipmap/ic_launcher',
      );
      const details = NotificationDetails(
        android: androidDetails,
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      );
      await _localNotif.show(
        id: DateTime.now().millisecondsSinceEpoch ~/ 1000,
        title: title,
        body: body,
        notificationDetails: details,
        payload: payload,
      );
    } catch (e) {
      debugPrint('[LocalNotif] showLocalAlert error: $e');
    }
  }

  // ── Test Event ────────────────────────────────────────────────────────────
  Future<void> sendTestEvent() async {
    // 1. Trigger local system heads-up notification with sound right on the device
    await showLocalAlert(
      title: '🧪 Akıllı Oda Bildirim Testi',
      body: 'FCM ve sistem bildirim mekanizması devrede! Ses ve uyarılar aktif.',
    );

    // 2. Also log event to Firebase RTDB for backend triggering
    try {
      final ref = _eventsRef.push();
      await ref.set({
        'type': 'test',
        'value': 0,
        'message': 'Test bildirimi',
        'ts': ServerValue.timestamp,
      });
    } catch (e) {
      debugPrint('[RTDB] sendTestEvent error: $e');
    }
  }
}
