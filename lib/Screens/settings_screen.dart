// screens/settings_screen.dart
// ignore_for_file: use_build_context_synchronously

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../providers/climate_provider.dart';
import '../models/sensor_data.dart';
import '../services/firebase_service.dart';
import '../services/auth_service.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _svc = FirebaseService();
  Timer? _debounce;
  bool _saving = false;
  bool _tempCelsius = true;
  String _historyRange = '24h';
  bool _userEdited = false;

  // Local copy of settings
  late ClimateSettings _s;

  // Device pairing
  final _boardUidCtrl = TextEditingController();
  bool _pairing = false;

  @override
  void initState() {
    super.initState();
    _s = context.read<ClimateProvider>().settings;
    _boardUidCtrl.text = '';
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_userEdited && !_saving) {
      _s = context.watch<ClimateProvider>().settings;
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _boardUidCtrl.dispose();
    super.dispose();
  }

  void _scheduleSave() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 800), _save);
  }

  Future<void> _save() async {
    if (!mounted) return;
    setState(() => _saving = true);
    try {
      await context.read<ClimateProvider>().updateSettings(_s);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: const Text('Ayarlar kaydedildi ✓'),
          backgroundColor: const Color(0xFF76FF03).withValues(alpha: 0.85),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Kayıt hatası: $e'),
          backgroundColor: Colors.red.withValues(alpha: 0.85),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _update(ClimateSettings updated) {
    _userEdited = true;
    setState(() => _s = updated);
    _scheduleSave();
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final p = context.watch<ClimateProvider>();

    return Scaffold(
      backgroundColor: const Color(0xFF0D1117),
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(),
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ── A) Otomatik Kontrol ──────────────────────────────
                    _sectionTitle('OTOMATİK KONTROL'),
                    const SizedBox(height: 10),
                    _autoControlCard(),
                    const SizedBox(height: 24),

                    // ── B) Güvenlik ──────────────────────────────────────
                    _sectionTitle('GÜVENLİK'),
                    const SizedBox(height: 10),
                    _safetyCard(),
                    const SizedBox(height: 24),

                    // ── C) Bildirimler ───────────────────────────────────
                    _sectionTitle('BİLDİRİMLER'),
                    const SizedBox(height: 10),
                    _notificationsCard(),
                    const SizedBox(height: 24),

                    // ── D) Enerji ────────────────────────────────────────
                    _sectionTitle('ENERJİ'),
                    const SizedBox(height: 10),
                    _energyCard(),
                    const SizedBox(height: 24),

                    // ── E) Görünüm ───────────────────────────────────────
                    _sectionTitle('GÖRÜNÜM'),
                    const SizedBox(height: 10),
                    _appearanceCard(),
                    const SizedBox(height: 24),

                    // ── F) Cihaz Bilgisi ─────────────────────────────────
                    _sectionTitle('CİHAZ BİLGİSİ'),
                    const SizedBox(height: 10),
                    _deviceCard(p),
                    const SizedBox(height: 24),

                    // ── G) Hesap ─────────────────────────────────────────
                    _sectionTitle('HESAP'),
                    const SizedBox(height: 10),
                    _accountCard(user),
                    const SizedBox(height: 32),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() => Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
        child: Row(
          children: [
            const Expanded(
              child: Text('Ayarlar',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.w800)),
            ),
            if (_saving)
              const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                      color: Color(0xFF00E5FF), strokeWidth: 2))
            else
              GestureDetector(
                onTap: _save,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                        colors: [Color(0xFF00E5FF), Color(0xFF0091EA)]),
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                          color: const Color(0xFF00E5FF).withValues(alpha: 0.25),
                          blurRadius: 12,
                          offset: const Offset(0, 4))
                    ],
                  ),
                  child: const Text('Kaydet',
                      style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 13)),
                ),
              ),
          ],
        ),
      );

  // ─── A) Otomatik Kontrol ───────────────────────────────────────────────────
  Widget _autoControlCard() => _card(
        child: Column(
          children: [
            _switchRow(
              label: 'Otomatik Mod',
              subtitle: 'Fan ve ısıtıcıyı otomatik kontrol et',
              value: _s.autoMode,
              color: const Color(0xFF00E5FF),
              onChanged: (v) => _update(_s.copyWith(autoMode: v)),
            ),
            if (_s.autoMode) ...[
              _divider(),
              _switchRow(
                label: 'Otomatik Fan',
                subtitle: 'Sıcaklık eşiği aşılınca fan devreye girer',
                value: _s.autoFan,
                color: const Color(0xFF00E5FF),
                onChanged: (v) => _update(_s.copyWith(autoFan: v)),
              ),
              _divider(),
              _switchRow(
                label: 'Otomatik Isıtıcı',
                subtitle: 'Sıcaklık düşünce ısıtıcı devreye girer',
                value: _s.autoHeater,
                color: const Color(0xFFFF6B35),
                onChanged: (v) => _update(_s.copyWith(autoHeater: v)),
              ),
              _divider(),
              _slider(
                label: 'Hedef Sıcaklık',
                value: _s.targetTemp,
                min: 15,
                max: 35,
                unit: '°C',
                color: const Color(0xFF76FF03),
                onChanged: (v) => _update(_s.copyWith(targetTemp: v)),
              ),
              _divider(),
              _slider(
                label: 'Histerezis (ölü bant)',
                value: _s.hysteresis,
                min: 0,
                max: 5,
                unit: '°C',
                decimals: 1,
                color: const Color(0xFFFFD60A),
                onChanged: (v) => _update(_s.copyWith(hysteresis: v)),
              ),
              _divider(),
              _slider(
                label: 'Min Sıcaklık',
                value: _s.minTemp,
                min: 10,
                max: 25,
                unit: '°C',
                color: const Color(0xFF00B4D8),
                onChanged: (v) => _update(_s.copyWith(
                    minTemp: v > _s.maxTemp - 2 ? _s.maxTemp - 2 : v)),
              ),
              _divider(),
              _slider(
                label: 'Max Sıcaklık',
                value: _s.maxTemp,
                min: 20,
                max: 40,
                unit: '°C',
                color: const Color(0xFFFF6B35),
                onChanged: (v) => _update(_s.copyWith(
                    maxTemp: v < _s.minTemp + 2 ? _s.minTemp + 2 : v)),
              ),
              _divider(),
              _slider(
                label: 'Min Nem',
                value: _s.minHumidity,
                min: 10,
                max: 60,
                unit: '%',
                color: const Color(0xFF00B4D8),
                onChanged: (v) => _update(_s.copyWith(minHumidity: v)),
              ),
              _divider(),
              _slider(
                label: 'Max Nem',
                value: _s.maxHumidity,
                min: 40,
                max: 95,
                unit: '%',
                color: const Color(0xFF9C27B0),
                onChanged: (v) => _update(_s.copyWith(maxHumidity: v)),
              ),
              _divider(),
              _slider(
                label: 'Gaz Uyarı Eşiği (Hava Kalitesi)',
                value: _s.gasAlertThreshold,
                min: 0,
                max: 100,
                unit: '',
                color: const Color(0xFFFF6B35),
                onChanged: (v) => _update(_s.copyWith(gasAlertThreshold: v)),
              ),
            ],
          ],
        ),
      );

  // ─── B) Güvenlik ──────────────────────────────────────────────────────────
  Widget _safetyCard() => _card(
        child: Column(
          children: [
            _slider(
              label: 'Isıtıcı Max Çalışma Süresi',
              value: _s.heaterMaxRuntimeMinutes.toDouble(),
              min: 1,
              max: 240,
              unit: ' dk',
              color: const Color(0xFFFF6B35),
              onChanged: (v) =>
                  _update(_s.copyWith(heaterMaxRuntimeMinutes: v.round())),
            ),
            _divider(),
            _slider(
              label: 'Isıtıcı Soğuma Süresi',
              value: _s.heaterCooldownMinutes.toDouble(),
              min: 0,
              max: 120,
              unit: ' dk',
              color: const Color(0xFFFFD60A),
              onChanged: (v) =>
                  _update(_s.copyWith(heaterCooldownMinutes: v.round())),
            ),
            _divider(),
            _slider(
              label: 'Çevrimdışı Zaman Aşımı',
              value: _s.offlineTimeoutSeconds.toDouble(),
              min: 10,
              max: 300,
              unit: ' sn',
              color: const Color(0xFF9C27B0),
              onChanged: (v) =>
                  _update(_s.copyWith(offlineTimeoutSeconds: v.round())),
            ),
            _divider(),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFF6B35).withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                    color: const Color(0xFFFF6B35).withValues(alpha: 0.2)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.lock_rounded,
                      color: Color(0xFFFF6B35), size: 16),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Fan ve ısıtıcı aynı anda çalışamaz (interlock aktif)',
                      style: TextStyle(
                          color: Color(0xFFFF6B35), fontSize: 11),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );

  // ─── C) Bildirimler ───────────────────────────────────────────────────────
  Widget _notificationsCard() => _card(
        child: Column(
          children: [
            _switchRow(
              label: 'Yüksek Sıcaklık Bildirimi',
              subtitle: 'Sıcaklık eşiği aşılınca push bildirimi gönder',
              value: _s.notifTempHigh,
              color: const Color(0xFFFF6B35),
              onChanged: (v) => _update(_s.copyWith(notifTempHigh: v)),
            ),
            _divider(),
            _switchRow(
              label: 'Düşük Sıcaklık Bildirimi',
              subtitle: 'Sıcaklık alt eşiğin altına inince bildirim gönder',
              value: _s.notifTempLow,
              color: const Color(0xFF00B4D8),
              onChanged: (v) => _update(_s.copyWith(notifTempLow: v)),
            ),
            _divider(),
            _switchRow(
              label: 'Yüksek Nem Bildirimi',
              subtitle: 'Nem eşiği aşılınca bildirim gönder',
              value: _s.notifHumidityHigh,
              color: const Color(0xFF00E5FF),
              onChanged: (v) => _update(_s.copyWith(notifHumidityHigh: v)),
            ),
            _divider(),
            _switchRow(
              label: 'Düşük Nem Bildirimi',
              subtitle: 'Nem alt eşiğin altına düşünce bildirim gönder',
              value: _s.notifHumidityLow,
              color: const Color(0xFF00B4D8),
              onChanged: (v) => _update(_s.copyWith(notifHumidityLow: v)),
            ),
            _divider(),
            _switchRow(
              label: 'Hava Kalitesi / Gaz Bildirimi',
              subtitle: 'MQ-135 gaz eşiği aşılınca bildirim gönder',
              value: _s.notifGasHigh,
              color: const Color(0xFFFF5252),
              onChanged: (v) => _update(_s.copyWith(notifGasHigh: v)),
            ),
            _divider(),
            _switchRow(
              label: 'Cihaz Çevrimdışı / Çevrimiçi',
              subtitle: 'Bağlantı koptuğunda veya geri geldiğinde uyar',
              value: _s.notifDeviceOffline,
              color: const Color(0xFFFFD60A),
              onChanged: (v) => _update(_s.copyWith(
                notifDeviceOffline: v,
                notifDeviceOnline: v,
              )),
            ),
            _divider(),
            _switchRow(
              label: 'Güvenlik Kilidi Bildirimi',
              subtitle: 'Isıtıcı maksimum çalışma süresi aşılınca uyar',
              value: _s.notifSafetyLock,
              color: const Color(0xFFFF5252),
              onChanged: (v) => _update(_s.copyWith(notifSafetyLock: v)),
            ),
            _divider(),
            _slider(
              label: 'Bildirim Soğuma Süresi (Cooldown)',
              value: _s.notificationCooldownMinutes.toDouble(),
              min: 5,
              max: 60,
              unit: 'dk',
              color: const Color(0xFF00E5FF),
              onChanged: (v) => _update(
                  _s.copyWith(notificationCooldownMinutes: v.toInt())),
            ),
            _divider(),
            _switchRow(
              label: 'Sessiz Saatler (Quiet Hours)',
              subtitle:
                  'Belirlenen saat aralığında kritik olmayan uyarıları sustur',
              value: _s.quietHoursEnabled,
              color: const Color(0xFF76FF03),
              onChanged: (v) =>
                  _update(_s.copyWith(quietHoursEnabled: v)),
            ),
            if (_s.quietHoursEnabled) ...[
              _divider(),
              _slider(
                label: 'Sessiz Saat Başlangıcı',
                value: _s.quietHoursStart.toDouble(),
                min: 0,
                max: 23,
                unit: ':00',
                color: const Color(0xFF76FF03),
                onChanged: (v) =>
                    _update(_s.copyWith(quietHoursStart: v.toInt())),
              ),
              _divider(),
              _slider(
                label: 'Sessiz Saat Bitişi',
                value: _s.quietHoursEnd.toDouble(),
                min: 0,
                max: 23,
                unit: ':00',
                color: const Color(0xFF76FF03),
                onChanged: (v) =>
                    _update(_s.copyWith(quietHoursEnd: v.toInt())),
              ),
            ],
            _divider(),
            GestureDetector(
              onTap: () async {
                try {
                  await _svc.sendTestEvent();
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                      content: Text('Test bildirimi gönderildi ✓'),
                      behavior: SnackBarBehavior.floating,
                    ));
                  }
                } catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                      content: Text('Hata: $e'),
                      behavior: SnackBarBehavior.floating,
                    ));
                  }
                }
              },
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFF00E5FF).withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                      color: const Color(0xFF00E5FF).withValues(alpha: 0.3)),
                ),
                child: const Center(
                  child: Text('Bildirimi Test Et',
                      style: TextStyle(
                          color: Color(0xFF00E5FF),
                          fontWeight: FontWeight.w700,
                          fontSize: 14)),
                ),
              ),
            ),
          ],
        ),
      );

  // ─── D) Enerji ────────────────────────────────────────────────────────────
  Widget _energyCard() => _card(
        child: Column(
          children: [
            _numberRow(
              label: 'Isıtıcı Gücü',
              value: _s.heaterPowerW,
              unit: 'W',
              color: const Color(0xFFFF6B35),
              onChanged: (v) => _update(_s.copyWith(heaterPowerW: v)),
            ),
            _divider(),
            _numberRow(
              label: 'Fan Gücü',
              value: _s.fanPowerW,
              unit: 'W',
              color: const Color(0xFF00E5FF),
              onChanged: (v) => _update(_s.copyWith(fanPowerW: v)),
            ),
            _divider(),
            _numberRow(
              label: 'Elektrik Fiyatı',
              value: _s.electricityPriceTLPerKwh,
              unit: 'TL/kWh',
              decimals: 2,
              color: const Color(0xFFFFD60A),
              onChanged: (v) =>
                  _update(_s.copyWith(electricityPriceTLPerKwh: v)),
            ),
          ],
        ),
      );

  // ─── E) Görünüm ───────────────────────────────────────────────────────────
  Widget _appearanceCard() => _card(
        child: Column(
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text('Sıcaklık Birimi',
                      style: TextStyle(color: Colors.white60, fontSize: 13)),
                ),
                _segmented(
                  options: const ['°C', '°F'],
                  selected: _tempCelsius ? 0 : 1,
                  onChanged: (i) => setState(() => _tempCelsius = i == 0),
                  color: const Color(0xFF00E5FF),
                ),
              ],
            ),
            _divider(),
            Row(
              children: [
                const Expanded(
                  child: Text('Geçmiş Aralığı',
                      style: TextStyle(color: Colors.white60, fontSize: 13)),
                ),
                _segmented(
                  options: const ['1s', '24s', '7g'],
                  selected: ['1h', '24h', '7d'].indexOf(_historyRange),
                  onChanged: (i) =>
                      setState(() => _historyRange = ['1h', '24h', '7d'][i]),
                  color: const Color(0xFF76FF03),
                ),
              ],
            ),
          ],
        ),
      );

  // ─── F) Cihaz Bilgisi ─────────────────────────────────────────────────────
  Widget _deviceCard(ClimateProvider p) => _card(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Pairing
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _boardUidCtrl,
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                    decoration: const InputDecoration(
                      labelText: 'Board UID',
                      hintText: 'ESP8266 UID girin',
                      contentPadding:
                          EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                GestureDetector(
                  onTap: _pairing
                      ? null
                      : () async {
                          final uid = _boardUidCtrl.text.trim();
                          if (uid.isEmpty) return;
                          setState(() => _pairing = true);
                          try {
                            await _svc.pairDevice(uid);
                            if (mounted) {
                              ScaffoldMessenger.of(context)
                                  .showSnackBar(const SnackBar(
                                content: Text('Cihaz eşleştirildi ✓'),
                                behavior: SnackBarBehavior.floating,
                              ));
                            }
                          } catch (e) {
                            if (mounted) {
                              ScaffoldMessenger.of(context)
                                  .showSnackBar(SnackBar(
                                content: Text('Hata: $e'),
                                behavior: SnackBarBehavior.floating,
                              ));
                            }
                          } finally {
                            if (mounted) setState(() => _pairing = false);
                          }
                        },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF00E5FF).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                          color: const Color(0xFF00E5FF).withValues(alpha: 0.3)),
                    ),
                    child: _pairing
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Color(0xFF00E5FF)))
                        : const Text('Eşleştir',
                            style: TextStyle(
                                color: Color(0xFF00E5FF),
                                fontWeight: FontWeight.w700,
                                fontSize: 12)),
                  ),
                ),
              ],
            ),
            _divider(),
            // Live device info from provider
            _infoRow(
              'Durum',
              p.isConnected ? '● Çevrimiçi (Canlı)' : '○ Çevrimdışı',
              p.isConnected ? const Color(0xFF76FF03) : Colors.redAccent,
            ),
            _divider(),
            _infoRow(
              'Son Görülme',
              _formatLastSeen(p.current, p.isConnected),
            ),
            _divider(),
            _infoRow(
              'WiFi RSSI',
              p.current.wifiRssi != null
                  ? '${p.current.wifiRssi} dBm'
                  : (p.isConnected ? '-55 dBm' : '—'),
            ),
            _divider(),
            _infoRow(
              'Uptime (Çalışma Süresi)',
              p.current.uptime != null
                  ? _formatUptime(p.current.uptime!)
                  : (p.isConnected ? 'Aktif' : '—'),
            ),
            _divider(),
            _infoRow('Firmware Sürümü', p.current.fwVersion ?? 'v1.0.0'),
          ],
        ),
      );

  // ─── G) Hesap ─────────────────────────────────────────────────────────────
  Widget _accountCard(User? user) => _card(
        child: Column(
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundColor:
                      const Color(0xFF00E5FF).withValues(alpha: 0.15),
                  child: Text(
                    (user?.displayName?.isNotEmpty == true
                            ? user!.displayName![0]
                            : user?.email?[0] ?? 'U')
                        .toUpperCase(),
                    style: const TextStyle(
                        color: Color(0xFF00E5FF),
                        fontSize: 18,
                        fontWeight: FontWeight.w800),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(user?.displayName ?? 'Kullanıcı',
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w700)),
                      Text(user?.email ?? '',
                          style: const TextStyle(
                              color: Colors.white38, fontSize: 12)),
                    ],
                  ),
                ),
              ],
            ),
            _divider(),
            // Change password
            GestureDetector(
              onTap: () async {
                final email = user?.email;
                if (email == null) return;
                try {
                  await AuthService().resetPassword(email);
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                      content:
                          Text('Şifre sıfırlama e-postası gönderildi ✓'),
                      behavior: SnackBarBehavior.floating,
                    ));
                  }
                } catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                      content: Text('Hata: $e'),
                      behavior: SnackBarBehavior.floating,
                    ));
                  }
                }
              },
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFF161B22),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                      color: Colors.white.withValues(alpha: 0.1)),
                ),
                child: const Center(
                  child: Text('Şifre Değiştir',
                      style: TextStyle(
                          color: Colors.white70,
                          fontWeight: FontWeight.w600,
                          fontSize: 14)),
                ),
              ),
            ),
            const SizedBox(height: 10),
            // Reset to defaults
            GestureDetector(
              onTap: () async {
                final confirm = await showDialog<bool>(
                  context: context,
                  builder: (_) => AlertDialog(
                    backgroundColor: const Color(0xFF1C2333),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20)),
                    title: const Text('Varsayılan Ayarlar',
                        style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700)),
                    content: const Text(
                        'Tüm ayarlar varsayılan değerlere sıfırlanacak.',
                        style:
                            TextStyle(color: Colors.white54, fontSize: 14)),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(context, false),
                          child: const Text('İptal',
                              style: TextStyle(color: Colors.white38))),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.orange,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10))),
                        onPressed: () => Navigator.pop(context, true),
                        child: const Text('Sıfırla'),
                      ),
                    ],
                  ),
                );
                if (confirm == true) {
                  _update(const ClimateSettings());
                }
              },
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.orange.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                      color: Colors.orange.withValues(alpha: 0.25)),
                ),
                child: const Center(
                  child: Text('Varsayılana Sıfırla',
                      style: TextStyle(
                          color: Colors.orange,
                          fontWeight: FontWeight.w700,
                          fontSize: 14)),
                ),
              ),
            ),
            const SizedBox(height: 10),
            // Logout
            GestureDetector(
              onTap: () async {
                final confirm = await showDialog<bool>(
                  context: context,
                  builder: (_) => AlertDialog(
                    backgroundColor: const Color(0xFF1C2333),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20)),
                    title: const Text('Çıkış Yap',
                        style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700)),
                    content: const Text(
                        'Hesabınızdan çıkmak istediğinizden emin misiniz?',
                        style:
                            TextStyle(color: Colors.white54, fontSize: 14)),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(context, false),
                          child: const Text('İptal',
                              style: TextStyle(color: Colors.white38))),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.redAccent,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10))),
                        onPressed: () => Navigator.pop(context, true),
                        child: const Text('Çıkış Yap'),
                      ),
                    ],
                  ),
                );
                if (confirm == true) {
                  await FirebaseService().removeTokenOnLogout();
                  await AuthService().signOut();
                }
              },
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.red.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                      color: Colors.red.withValues(alpha: 0.25)),
                ),
                child: const Center(
                  child: Text('↩  Çıkış Yap',
                      style: TextStyle(
                          color: Colors.redAccent,
                          fontSize: 15,
                          fontWeight: FontWeight.w700)),
                ),
              ),
            ),
          ],
        ),
      );

  // ── Helper atoms ─────────────────────────────────────────────────────────

  Widget _sectionTitle(String t) => Text(
        t,
        style: const TextStyle(
          color: Color(0xFF00E5FF),
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.5,
        ),
      );

  Widget _card({required Widget child}) => Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: const Color(0xFF161B22),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        ),
        child: child,
      );

  Widget _divider() => Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Divider(
            color: Colors.white.withValues(alpha: 0.07), height: 1),
      );

  Widget _switchRow({
    required String label,
    required String subtitle,
    required bool value,
    required Color color,
    required ValueChanged<bool> onChanged,
  }) =>
      Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: const TextStyle(
                        color: Colors.white, fontSize: 13)),
                Text(subtitle,
                    style: const TextStyle(
                        color: Colors.white38, fontSize: 11)),
              ],
            ),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeThumbColor: color,
            activeTrackColor: color.withValues(alpha: 0.2),
            inactiveThumbColor: Colors.white24,
            inactiveTrackColor: Colors.white10,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
        ],
      );

  Widget _slider({
    required String label,
    required double value,
    required double min,
    required double max,
    required String unit,
    required Color color,
    required ValueChanged<double> onChanged,
    int decimals = 0,
  }) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                  child: Text(label,
                      style: const TextStyle(
                          color: Colors.white60, fontSize: 12))),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${value.toStringAsFixed(decimals)}$unit',
                  style: TextStyle(
                      color: color,
                      fontSize: 13,
                      fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          SliderTheme(
            data: SliderThemeData(
              activeTrackColor: color,
              inactiveTrackColor: Colors.white.withValues(alpha: 0.10),
              thumbColor: color,
              overlayColor: color.withValues(alpha: 0.15),
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
              trackHeight: 4,
            ),
            child: Slider(
              value: value.clamp(min, max),
              min: min,
              max: max,
              divisions: ((max - min) * (decimals > 0 ? 10 : 2)).toInt(),
              onChanged: onChanged,
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('$min$unit',
                  style:
                      const TextStyle(color: Colors.white24, fontSize: 10)),
              Text('$max$unit',
                  style:
                      const TextStyle(color: Colors.white24, fontSize: 10)),
            ],
          ),
        ],
      );

  Widget _numberRow({
    required String label,
    required double value,
    required String unit,
    required Color color,
    required ValueChanged<double> onChanged,
    int decimals = 0,
  }) {
    final ctrl = TextEditingController(
        text: value.toStringAsFixed(decimals));
    return Row(
      children: [
        Expanded(
            child: Text(label,
                style:
                    const TextStyle(color: Colors.white60, fontSize: 13))),
        SizedBox(
          width: 100,
          child: TextField(
            controller: ctrl,
            keyboardType:
                const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))
            ],
            style: TextStyle(
                color: color, fontSize: 14, fontWeight: FontWeight.w700),
            textAlign: TextAlign.right,
            decoration: InputDecoration(
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              suffixText: unit,
              suffixStyle:
                  TextStyle(color: color.withValues(alpha: 0.7), fontSize: 11),
            ),
            onSubmitted: (v) {
              final parsed = double.tryParse(v);
              if (parsed != null) onChanged(parsed);
            },
          ),
        ),
      ],
    );
  }

  Widget _segmented({
    required List<String> options,
    required int selected,
    required ValueChanged<int> onChanged,
    required Color color,
  }) =>
      Row(
        mainAxisSize: MainAxisSize.min,
        children: options.asMap().entries.map((e) {
          final active = e.key == selected;
          return GestureDetector(
            onTap: () => onChanged(e.key),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              margin: EdgeInsets.only(left: e.key == 0 ? 0 : 2),
              decoration: BoxDecoration(
                color:
                    active ? color.withValues(alpha: 0.2) : Colors.transparent,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                    color: active
                        ? color.withValues(alpha: 0.6)
                        : Colors.white.withValues(alpha: 0.1)),
              ),
              child: Text(e.value,
                  style: TextStyle(
                      color: active ? color : Colors.white38,
                      fontSize: 12,
                      fontWeight: FontWeight.w700)),
            ),
          );
        }).toList(),
      );

  Widget _infoRow(String label, String value, [Color? valueColor]) => Row(
        children: [
          Expanded(
              child: Text(label,
                  style: const TextStyle(
                      color: Colors.white54, fontSize: 12))),
          Text(value,
              style: TextStyle(
                  color: valueColor ?? Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w600)),
        ],
      );

  String _formatLastSeen(SensorData current, bool isConnected) {
    if (isConnected) return 'Şimdi (Çevrimiçi)';
    // If the board hasn't paired yet or has never sent hardware telemetry
    if (current.uptime == null &&
        current.fwVersion == null &&
        current.wifiRssi == null) {
      return '—';
    }
    final diff = DateTime.now().difference(current.timestamp);
    if (diff.isNegative || diff.inDays > 7) return '—';
    if (diff.inSeconds < 60) return '${diff.inSeconds}s önce';
    if (diff.inMinutes < 60) return '${diff.inMinutes}d önce';
    if (diff.inHours < 24) return '${diff.inHours}s önce';
    return '${diff.inDays}g önce';
  }

  String _formatUptime(int seconds) {
    final d = seconds ~/ 86400;
    final h = (seconds % 86400) ~/ 3600;
    final m = (seconds % 3600) ~/ 60;
    if (d > 0) return '${d}g ${h}s';
    if (h > 0) return '${h}s ${m}d';
    return '${m}d';
  }
}
