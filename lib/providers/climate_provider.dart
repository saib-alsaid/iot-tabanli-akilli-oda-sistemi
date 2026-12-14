// providers/climate_provider.dart
import 'dart:async';
import 'package:flutter/material.dart';
import '../models/sensor_data.dart';
import '../services/firebase_service.dart';

class ClimateProvider extends ChangeNotifier {
  final _svc = FirebaseService();

  SensorData _current = SensorData(
    temperature: 24.0,
    humidity: 55.0,
    gasRaw: 0,
    airQualityIndex: 0,
    fanRunning: false,
    heaterRunning: false,
    timestamp: DateTime.now(),
  );

  bool _fanOn = false;
  bool _heaterOn = false;

  // ── Pending Logic ──────────────────────────────────────────────────────
  bool _isPending = false;
  Timer? _pendingTimer;

  ClimateThresholds _thresholds = const ClimateThresholds();
  ClimateSettings _settings = const ClimateSettings();
  final List<SensorData> _history = [];
  Map<String, dynamic> _energyStats = {};
  bool _isConnected = false;
  String _connectionStatus = 'Connecting…';

  StreamSubscription<SensorData>? _sub;
  StreamSubscription<Map<String, dynamic>>? _cmdSub;

  // ── Getters ──────────────────────────────────────────────────────────────
  SensorData get current => _current;
  ClimateThresholds get thresholds => _thresholds;
  ClimateSettings get settings => _settings;
  List<SensorData> get history => _history;
  Map<String, dynamic> get energyStats => _energyStats;
  bool get isConnected => _isConnected;
  String get connectionStatus => _connectionStatus;

  bool get fanOn => _fanOn;
  bool get heaterOn => _heaterOn;

  bool get fanShouldRun =>
      _thresholds.autoMode && _current.temperature > _thresholds.maxTemp;
  bool get heaterShouldRun =>
      _thresholds.autoMode && _current.temperature < _thresholds.minTemp;

  Color get tempColor {
    final t = _current.temperature;
    if (t < _thresholds.minTemp) return const Color(0xFF00B4D8);
    if (t > _thresholds.maxTemp) return const Color(0xFFFF6B35);
    return const Color(0xFF76FF03);
  }

  String get tempStatus {
    final t = _current.temperature;
    if (t < _thresholds.minTemp) return 'Çok Soğuk';
    if (t > _thresholds.maxTemp) return 'Çok Sıcak';
    return 'Konforlu';
  }

  String get humidityStatus {
    final h = _current.humidity;
    if (h < _thresholds.minHumidity) return 'Kuru';
    if (h > _thresholds.maxHumidity) return 'Nemli';
    return 'Optimal';
  }

  // ── Init ──────────────────────────────────────────────────────────────────
  Future<void> init() async {
    // Load settings first, derive thresholds from them
    _settings = await _svc.loadSettings();
    _thresholds = ClimateThresholds.fromSettings(_settings);
    // Load history from RTDB
    final hist = await _svc.loadHistory();
    _history.addAll(hist);
    // Load energy stats using settings power values
    _energyStats = await _svc.loadEnergyStats(
      heaterPowerW: _settings.heaterPowerW,
      fanPowerW: _settings.fanPowerW,
      priceTLPerKwh: _settings.electricityPriceTLPerKwh,
    );
    notifyListeners();
    _subscribeToFirebase();
    _subscribeToCommands();
  }

  DateTime? _lastDataReceivedAt;
  Timer? _offlineCheckTimer;

  void _subscribeToFirebase() {
    _sub?.cancel();
    _offlineCheckTimer?.cancel();

    _offlineCheckTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      _checkConnectionHealth();
    });

    _sub = _svc.sensorStream.listen(
      (data) {
        _lastDataReceivedAt = DateTime.now();
        _isConnected = true;
        _connectionStatus = 'Bağlandı';

        if (!_isPending) {
          _fanOn = data.fanRunning;
          _heaterOn = data.heaterRunning;
        }

        _current = data;
        _history.add(_current);
        if (_history.length > 200) _history.removeAt(0);

        notifyListeners();

        if (_thresholds.autoMode) _runAutoLogic();

        if (_history.length % 5 == 0) {
          _svc.saveHistoryEntry(_current);
          _refreshEnergy();
        }
      },
      onError: (err) {
        debugPrint('[ClimateProvider] sensorStream error: $err');
        _isConnected = false;
        _connectionStatus = 'Bağlantı Hatası';
        notifyListeners();
      },
    );
  }

  void _checkConnectionHealth() {
    if (_lastDataReceivedAt == null) {
      if (_isConnected) {
        _isConnected = false;
        _connectionStatus = 'Bağlantı Kesildi';
        notifyListeners();
      }
      return;
    }
    final diff = DateTime.now().difference(_lastDataReceivedAt!).inSeconds;
    final online = diff < _settings.offlineTimeoutSeconds;
    if (online != _isConnected) {
      _isConnected = online;
      _connectionStatus = _isConnected ? 'Bağlandı' : 'Bağlantı Kesildi';
      notifyListeners();
    }
  }

  void _subscribeToCommands() {
    _cmdSub?.cancel();
    _cmdSub = _svc.commandStream.listen((cmdMap) {
      if (_isPending) return;

      final newFan = (cmdMap['fan'] ?? 0) == 1;
      final newHeater = (cmdMap['heater'] ?? 0) == 1;

      bool changed = false;
      if (newFan != _fanOn) {
        _fanOn = newFan;
        changed = true;
      }
      if (newHeater != _heaterOn) {
        _heaterOn = newHeater;
        changed = true;
      }

      if (changed) {
        _current = _current.copyWith(
          fanRunning: _fanOn,
          heaterRunning: _heaterOn,
        );
        notifyListeners();
      }
    });
  }

  Future<void> _runAutoLogic() async {
    if (!_thresholds.autoMode) return;
    final temp = _current.temperature;
    final hum = _current.humidity;

    bool newFan = _fanOn;
    bool newHeater = _heaterOn;

    if (temp > _thresholds.maxTemp) {
      newFan = true;
      newHeater = false;
    } else if (temp < _thresholds.minTemp) {
      newHeater = true;
      newFan = false;
    } else {
      newFan = false;
      newHeater = false;
    }

    if (hum > _thresholds.maxHumidity) newFan = true;

    if (newFan == _fanOn && newHeater == _heaterOn) return;

    if (newFan != _fanOn) await toggleFan(newFan);
    if (newHeater != _heaterOn) await toggleHeater(newHeater);
  }

  Future<void> _refreshEnergy() async {
    _energyStats = await _svc.loadEnergyStats(
      heaterPowerW: _settings.heaterPowerW,
      fanPowerW: _settings.fanPowerW,
      priceTLPerKwh: _settings.electricityPriceTLPerKwh,
    );
    notifyListeners();
  }

  // ── Commands ──────────────────────────────────────────────────────────────
  Future<void> sendFanCommand(bool on) async {
    await _svc.sendFanCommand(on);
  }

  Future<void> sendHeaterCommand(bool on) async {
    await _svc.sendHeaterCommand(on);
  }

  // ── Manual Toggle ─────────────────────────────────────────────────────────
  Future<void> toggleFan(bool on) async {
    _startPending();
    _fanOn = on;
    _current = _current.copyWith(fanRunning: on);
    notifyListeners();

    await sendFanCommand(on);
    _endPendingAfterDelay();
  }

  Future<void> toggleHeater(bool on) async {
    _startPending();
    if (on && _fanOn) {
      _fanOn = false;
      _current = _current.copyWith(fanRunning: false);
      await sendFanCommand(false);
    }
    _heaterOn = on;
    _current = _current.copyWith(heaterRunning: on);
    notifyListeners();

    await sendHeaterCommand(on);
    _endPendingAfterDelay();
  }

  void _startPending() {
    _isPending = true;
    _pendingTimer?.cancel();
  }

  void _endPendingAfterDelay() {
    _pendingTimer?.cancel();
    _pendingTimer = Timer(const Duration(milliseconds: 800), () {
      _isPending = false;
    });
  }

  // ── Thresholds update ──────────────────────────────────────────────────────
  Future<void> updateThresholds(ClimateThresholds t) async {
    _thresholds = t;
    // Persist by merging into settings
    await _svc.saveThresholds(t);
    notifyListeners();
    if (_thresholds.autoMode) _runAutoLogic();
  }

  // ── Settings update ───────────────────────────────────────────────────────
  Future<void> updateSettings(ClimateSettings s) async {
    _settings = s;
    _thresholds = ClimateThresholds.fromSettings(s);
    await _svc.saveSettings(s);
    notifyListeners();
  }

  @override
  void dispose() {
    _sub?.cancel();
    _cmdSub?.cancel();
    _pendingTimer?.cancel();
    _offlineCheckTimer?.cancel();
    super.dispose();
  }
}
