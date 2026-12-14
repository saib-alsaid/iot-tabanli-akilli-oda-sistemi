// models/sensor_data.dart
// Data model for DHT11/22 + MQ-135 readings and device states from Firebase Realtime DB.
// ignore_for_file: unnecessary_this

class SensorData {
  final double temperature;
  final double humidity;
  final double gasRaw;
  final int airQualityIndex; // 0-100 relative index
  final bool fanRunning;
  final bool heaterRunning;
  final DateTime timestamp;
  final int? wifiRssi;
  final int? uptime;
  final String? lastCommandAck;
  final int? commandLatencyMs;
  final String? fwVersion;

  const SensorData({
    required this.temperature,
    required this.humidity,
    required this.gasRaw,
    required this.airQualityIndex,
    required this.fanRunning,
    required this.heaterRunning,
    required this.timestamp,
    this.wifiRssi,
    this.uptime,
    this.lastCommandAck,
    this.commandLatencyMs,
    this.fwVersion,
  });

  static int? _parseInt(dynamic val) {
    if (val == null) return null;
    if (val is num) return val.toInt();
    if (val is String) return int.tryParse(val);
    return null;
  }

  static double _parseDouble(dynamic val, [double defaultVal = 0.0]) {
    if (val == null) return defaultVal;
    if (val is num) return val.toDouble();
    if (val is String) return double.tryParse(val) ?? defaultVal;
    return defaultVal;
  }

  static DateTime _parseTimestamp(dynamic rawTs) {
    if (rawTs == null) return DateTime.now();
    if (rawTs is num) {
      final n = rawTs.toInt();
      // Epoch milliseconds (e.g. 1700000000000+)
      if (n > 1000000000000) {
        return DateTime.fromMillisecondsSinceEpoch(n);
      }
      // Epoch seconds (e.g. 1700000000+)
      if (n > 1000000000) {
        return DateTime.fromMillisecondsSinceEpoch(n * 1000);
      }
    }
    // Small numbers (millis() or seconds since board boot)
    // represent immediate fresh telemetry from the board
    return DateTime.now();
  }

  factory SensorData.fromMap(Map<dynamic, dynamic> map) {
    final gas = _parseDouble(map['gas'], 0.0);
    int aqi = _parseInt(map['airQualityIndex']) ?? 0;
    if (aqi == 0 && gas > 0) {
      // Auto-compute AQI from raw MQ-135 reading (0-1023 mapped to 0-100)
      aqi = ((gas / 1023.0) * 100).round().clamp(0, 100);
    }

    return SensorData(
      temperature: _parseDouble(map['temperature'], 24.0),
      humidity: _parseDouble(map['humidity'], 50.0),
      gasRaw: gas,
      airQualityIndex: aqi,
      fanRunning: map['fan'] == true || map['fan'] == 1 || map['fan'] == '1',
      heaterRunning: map['heater'] == true || map['heater'] == 1 || map['heater'] == '1',
      timestamp: _parseTimestamp(map['timestamp']),
      wifiRssi: _parseInt(map['wifiRssi']),
      uptime: _parseInt(map['uptime']),
      lastCommandAck: map['lastCommandAck']?.toString(),
      commandLatencyMs: _parseInt(map['commandLatencyMs']),
      fwVersion: map['fwVersion']?.toString(),
    );
  }

  Map<String, dynamic> toMap() => {
        'temperature': temperature,
        'humidity': humidity,
        'gas': gasRaw,
        'airQualityIndex': airQualityIndex,
        'fan': fanRunning,
        'heater': heaterRunning,
        'timestamp': timestamp.millisecondsSinceEpoch,
        if (wifiRssi != null) 'wifiRssi': wifiRssi,
        if (uptime != null) 'uptime': uptime,
        if (lastCommandAck != null) 'lastCommandAck': lastCommandAck,
        if (commandLatencyMs != null)
          'commandLatencyMs': commandLatencyMs,
        if (fwVersion != null) 'fwVersion': fwVersion,
      };

  SensorData copyWith({
    double? temperature,
    double? humidity,
    double? gasRaw,
    int? airQualityIndex,
    bool? fanRunning,
    bool? heaterRunning,
    DateTime? timestamp,
    int? wifiRssi,
    int? uptime,
    String? lastCommandAck,
    int? commandLatencyMs,
    String? fwVersion,
  }) =>
      SensorData(
        temperature: temperature ?? this.temperature,
        humidity: humidity ?? this.humidity,
        gasRaw: gasRaw ?? this.gasRaw,
        airQualityIndex: airQualityIndex ?? this.airQualityIndex,
        fanRunning: fanRunning ?? this.fanRunning,
        heaterRunning: heaterRunning ?? this.heaterRunning,
        timestamp: timestamp ?? this.timestamp,
        wifiRssi: wifiRssi ?? this.wifiRssi,
        uptime: uptime ?? this.uptime,
        lastCommandAck: lastCommandAck ?? this.lastCommandAck,
        commandLatencyMs: commandLatencyMs ?? this.commandLatencyMs,
        fwVersion: fwVersion ?? this.fwVersion,
      );
}

// ── Climate settings stored in smart_room/{ownerUid}/settings ──
class ClimateSettings {
  final bool autoMode;
  final bool autoFan;
  final bool autoHeater;
  final double targetTemp;
  final double minTemp;
  final double maxTemp;
  final double hysteresis;
  final double minHumidity;
  final double maxHumidity;
  final double gasAlertThreshold; // air quality index threshold 0-100
  final int heaterMaxRuntimeMinutes;
  final int heaterCooldownMinutes;
  final int offlineTimeoutSeconds;
  final double heaterPowerW;
  final double fanPowerW;
  final double electricityPriceTLPerKwh;

  // Notification controls
  final bool notifTempHigh;
  final bool notifTempLow;
  final bool notifHumidityHigh;
  final bool notifHumidityLow;
  final bool notifGasHigh;
  final bool notifDeviceOffline;
  final bool notifDeviceOnline;
  final bool notifSafetyLock;
  final int notificationCooldownMinutes;
  final bool quietHoursEnabled;
  final int quietHoursStart;
  final int quietHoursEnd;

  const ClimateSettings({
    this.autoMode = true,
    this.autoFan = true,
    this.autoHeater = true,
    this.targetTemp = 22.0,
    this.minTemp = 18.0,
    this.maxTemp = 30.0,
    this.hysteresis = 0.5,
    this.minHumidity = 40.0,
    this.maxHumidity = 60.0,
    this.gasAlertThreshold = 70.0,
    this.heaterMaxRuntimeMinutes = 120,
    this.heaterCooldownMinutes = 30,
    this.offlineTimeoutSeconds = 60,
    this.heaterPowerW = 1500.0,
    this.fanPowerW = 50.0,
    this.electricityPriceTLPerKwh = 2.5,
    this.notifTempHigh = true,
    this.notifTempLow = true,
    this.notifHumidityHigh = true,
    this.notifHumidityLow = true,
    this.notifGasHigh = true,
    this.notifDeviceOffline = true,
    this.notifDeviceOnline = true,
    this.notifSafetyLock = true,
    this.notificationCooldownMinutes = 15,
    this.quietHoursEnabled = false,
    this.quietHoursStart = 23,
    this.quietHoursEnd = 7,
  });

  factory ClimateSettings.fromMap(Map<dynamic, dynamic> map) => ClimateSettings(
        autoMode: map['autoMode'] ?? true,
        autoFan: map['autoFan'] ?? true,
        autoHeater: map['autoHeater'] ?? true,
        targetTemp: (map['targetTemp'] ?? 22.0).toDouble(),
        minTemp: (map['minTemp'] ?? 18.0).toDouble(),
        maxTemp: (map['maxTemp'] ?? 30.0).toDouble(),
        hysteresis: (map['hysteresis'] ?? 0.5).toDouble(),
        minHumidity: (map['minHumidity'] ?? 40.0).toDouble(),
        maxHumidity: (map['maxHumidity'] ?? 60.0).toDouble(),
        gasAlertThreshold: (map['gasAlertThreshold'] ?? 70.0).toDouble(),
        heaterMaxRuntimeMinutes: (map['heaterMaxRuntimeMinutes'] ?? 120).toInt(),
        heaterCooldownMinutes: (map['heaterCooldownMinutes'] ?? 30).toInt(),
        offlineTimeoutSeconds: (map['offlineTimeoutSeconds'] ?? 60).toInt(),
        heaterPowerW: (map['heaterPowerW'] ?? 1500.0).toDouble(),
        fanPowerW: (map['fanPowerW'] ?? 50.0).toDouble(),
        electricityPriceTLPerKwh:
            (map['electricityPriceTLPerKwh'] ?? 2.5).toDouble(),
        notifTempHigh: map['notifTempHigh'] ?? true,
        notifTempLow: map['notifTempLow'] ?? true,
        notifHumidityHigh: map['notifHumidityHigh'] ?? true,
        notifHumidityLow: map['notifHumidityLow'] ?? true,
        notifGasHigh: map['notifGasHigh'] ?? true,
        notifDeviceOffline: map['notifDeviceOffline'] ?? true,
        notifDeviceOnline: map['notifDeviceOnline'] ?? true,
        notifSafetyLock: map['notifSafetyLock'] ?? true,
        notificationCooldownMinutes:
            (map['notificationCooldownMinutes'] ?? 15).toInt(),
        quietHoursEnabled: map['quietHoursEnabled'] ?? false,
        quietHoursStart: (map['quietHoursStart'] ?? 23).toInt(),
        quietHoursEnd: (map['quietHoursEnd'] ?? 7).toInt(),
      );

  Map<String, dynamic> toMap() => {
        'autoMode': autoMode,
        'autoFan': autoFan,
        'autoHeater': autoHeater,
        'targetTemp': targetTemp,
        'minTemp': minTemp,
        'maxTemp': maxTemp,
        'hysteresis': hysteresis,
        'minHumidity': minHumidity,
        'maxHumidity': maxHumidity,
        'gasAlertThreshold': gasAlertThreshold,
        'heaterMaxRuntimeMinutes': heaterMaxRuntimeMinutes,
        'heaterCooldownMinutes': heaterCooldownMinutes,
        'offlineTimeoutSeconds': offlineTimeoutSeconds,
        'heaterPowerW': heaterPowerW,
        'fanPowerW': fanPowerW,
        'electricityPriceTLPerKwh': electricityPriceTLPerKwh,
        'notifTempHigh': notifTempHigh,
        'notifTempLow': notifTempLow,
        'notifHumidityHigh': notifHumidityHigh,
        'notifHumidityLow': notifHumidityLow,
        'notifGasHigh': notifGasHigh,
        'notifDeviceOffline': notifDeviceOffline,
        'notifDeviceOnline': notifDeviceOnline,
        'notifSafetyLock': notifSafetyLock,
        'notificationCooldownMinutes': notificationCooldownMinutes,
        'quietHoursEnabled': quietHoursEnabled,
        'quietHoursStart': quietHoursStart,
        'quietHoursEnd': quietHoursEnd,
      };

  ClimateSettings copyWith({
    bool? autoMode,
    bool? autoFan,
    bool? autoHeater,
    double? targetTemp,
    double? minTemp,
    double? maxTemp,
    double? hysteresis,
    double? minHumidity,
    double? maxHumidity,
    double? gasAlertThreshold,
    int? heaterMaxRuntimeMinutes,
    int? heaterCooldownMinutes,
    int? offlineTimeoutSeconds,
    double? heaterPowerW,
    double? fanPowerW,
    double? electricityPriceTLPerKwh,
    bool? notifTempHigh,
    bool? notifTempLow,
    bool? notifHumidityHigh,
    bool? notifHumidityLow,
    bool? notifGasHigh,
    bool? notifDeviceOffline,
    bool? notifDeviceOnline,
    bool? notifSafetyLock,
    int? notificationCooldownMinutes,
    bool? quietHoursEnabled,
    int? quietHoursStart,
    int? quietHoursEnd,
  }) =>
      ClimateSettings(
        autoMode: autoMode ?? this.autoMode,
        autoFan: autoFan ?? this.autoFan,
        autoHeater: autoHeater ?? this.autoHeater,
        targetTemp: targetTemp ?? this.targetTemp,
        minTemp: minTemp ?? this.minTemp,
        maxTemp: maxTemp ?? this.maxTemp,
        hysteresis: hysteresis ?? this.hysteresis,
        minHumidity: minHumidity ?? this.minHumidity,
        maxHumidity: maxHumidity ?? this.maxHumidity,
        gasAlertThreshold:
            gasAlertThreshold ?? this.gasAlertThreshold,
        heaterMaxRuntimeMinutes:
            heaterMaxRuntimeMinutes ?? this.heaterMaxRuntimeMinutes,
        heaterCooldownMinutes:
            heaterCooldownMinutes ?? this.heaterCooldownMinutes,
        offlineTimeoutSeconds:
            offlineTimeoutSeconds ?? this.offlineTimeoutSeconds,
        heaterPowerW: heaterPowerW ?? this.heaterPowerW,
        fanPowerW: fanPowerW ?? this.fanPowerW,
        electricityPriceTLPerKwh:
            electricityPriceTLPerKwh ?? this.electricityPriceTLPerKwh,
        notifTempHigh: notifTempHigh ?? this.notifTempHigh,
        notifTempLow: notifTempLow ?? this.notifTempLow,
        notifHumidityHigh: notifHumidityHigh ?? this.notifHumidityHigh,
        notifHumidityLow: notifHumidityLow ?? this.notifHumidityLow,
        notifGasHigh: notifGasHigh ?? this.notifGasHigh,
        notifDeviceOffline: notifDeviceOffline ?? this.notifDeviceOffline,
        notifDeviceOnline: notifDeviceOnline ?? this.notifDeviceOnline,
        notifSafetyLock: notifSafetyLock ?? this.notifSafetyLock,
        notificationCooldownMinutes:
            notificationCooldownMinutes ?? this.notificationCooldownMinutes,
        quietHoursEnabled: quietHoursEnabled ?? this.quietHoursEnabled,
        quietHoursStart: quietHoursStart ?? this.quietHoursStart,
        quietHoursEnd: quietHoursEnd ?? this.quietHoursEnd,
      );

  /// Validation: min < target < max, sane ranges
  bool get isValid {
    if (minTemp >= targetTemp || targetTemp >= maxTemp) return false;
    if (minTemp < 10 || maxTemp > 40) return false;
    if (hysteresis < 0 || hysteresis > 5) return false;
    if (minHumidity < 0 || maxHumidity > 100) return false;
    if (minHumidity >= maxHumidity) return false;
    if (gasAlertThreshold < 0 || gasAlertThreshold > 100) return false;
    if (heaterMaxRuntimeMinutes < 1 || heaterMaxRuntimeMinutes > 1440) {
      return false;
    }
    if (heaterCooldownMinutes < 0 || heaterCooldownMinutes > 120) {
      return false;
    }
    if (offlineTimeoutSeconds < 10 || offlineTimeoutSeconds > 300) {
      return false;
    }
    if (notificationCooldownMinutes < 1 || notificationCooldownMinutes > 120) {
      return false;
    }
    if (quietHoursStart < 0 || quietHoursStart > 23) {
      return false;
    }
    if (quietHoursEnd < 0 || quietHoursEnd > 23) {
      return false;
    }
    return true;
  }
}

// ── Climate thresholds for gauge/indicator display ──────────────────────────
class ClimateThresholds {
  final double minTemp;
  final double maxTemp;
  final double minHumidity;
  final double maxHumidity;
  final bool autoMode;

  const ClimateThresholds({
    this.minTemp = 18.0,
    this.maxTemp = 30.0,
    this.minHumidity = 40.0,
    this.maxHumidity = 60.0,
    this.autoMode = true,
  });

  factory ClimateThresholds.fromMap(Map<dynamic, dynamic> map) =>
      ClimateThresholds(
        minTemp: (map['minTemp'] ?? 18.0).toDouble(),
        maxTemp: (map['maxTemp'] ?? 30.0).toDouble(),
        minHumidity: (map['minHumidity'] ?? 40.0).toDouble(),
        maxHumidity: (map['maxHumidity'] ?? 60.0).toDouble(),
        autoMode: map['autoMode'] ?? true,
      );

  /// Build from full ClimateSettings
  factory ClimateThresholds.fromSettings(ClimateSettings s) =>
      ClimateThresholds(
        minTemp: s.minTemp,
        maxTemp: s.maxTemp,
        minHumidity: s.minHumidity,
        maxHumidity: s.maxHumidity,
        autoMode: s.autoMode,
      );

  Map<String, dynamic> toMap() => {
        'minTemp': minTemp,
        'maxTemp': maxTemp,
        'minHumidity': minHumidity,
        'maxHumidity': maxHumidity,
        'autoMode': autoMode,
      };

  ClimateThresholds copyWith({
    double? minTemp,
    double? maxTemp,
    double? minHumidity,
    double? maxHumidity,
    bool? autoMode,
  }) =>
      ClimateThresholds(
        minTemp: minTemp ?? this.minTemp,
        maxTemp: maxTemp ?? this.maxTemp,
        minHumidity: minHumidity ?? this.minHumidity,
        maxHumidity: maxHumidity ?? this.maxHumidity,
        autoMode: autoMode ?? this.autoMode,
      );
}
