// screens/home_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../providers/climate_provider.dart';
import '../services/auth_service.dart';
import '../widgets/climate_gauge.dart';
import '../widgets/device_control_card.dart';
import '../widgets/humidity_card.dart';
import '../widgets/threshold_indicator.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    return Scaffold(
      backgroundColor: const Color(0xFF0D1117),
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(context, user),
            _buildStatusBanner(context),
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  children: [
                    const SizedBox(height: 12),
                    const _TemperatureGaugeCard(),
                    const SizedBox(height: 20),
                    const HumidityCard(),
                    const SizedBox(height: 20),
                    const _AirQualityCard(),
                    const SizedBox(height: 20),
                    const ThresholdIndicator(),
                    const SizedBox(height: 20),
                    _buildDeviceControlRow(context),
                    const SizedBox(height: 24),
                    _buildAutoModeCard(context),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Header ────────────────────────────────────────────────────────────
  Widget _buildHeader(BuildContext context, User? user) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Merhaba, ${user?.displayName?.split(' ').first ?? 'Kullanıcı'} 👋',
                  style: const TextStyle(color: Colors.white38, fontSize: 13),
                ),
                const Text('Akıllı Oda',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.3,
                    )),
              ],
            ),
          ),
          // Live/Offline pill
          Consumer<ClimateProvider>(
            // ignore: unnecessary_underscores
            builder: (_, p, __) => GestureDetector(
              onTap: null,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                  color: p.isConnected
                      
                      ? const Color(0xFF76FF03).withValues(alpha:0.12)
                      
                      : Colors.red.withValues(alpha:0.12),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                      color: p.isConnected
                          
                          ? const Color(0xFF76FF03).withValues(alpha:0.4)
                          
                          : Colors.red.withValues(alpha:0.3)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: p.isConnected
                            ? const Color(0xFF76FF03)
                            : Colors.red,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      p.isConnected ? 'Live' : 'Offline',
                      style: TextStyle(
                        color: p.isConnected
                            ? const Color(0xFF76FF03)
                            : Colors.red[300],
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          // ── زر القائمة (تسجيل الخروج + إغلاق التطبيق) ────────────────
          _UserMenuButton(),
        ],
      ),
    );
  }

  Widget _buildStatusBanner(BuildContext context) {
    return Consumer<ClimateProvider>(
      builder: (_, p, child) {
        if (p.isConnected) return const SizedBox.shrink();
        return Container(
          margin: const EdgeInsets.fromLTRB(20, 0, 20, 6),
          padding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xFFFF6B35).withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
                color: const Color(0xFFFF6B35).withValues(alpha: 0.3)),
          ),
          child: const Row(children: [
            Icon(Icons.wifi_off_rounded,
                color: Color(0xFFFF6B35), size: 18),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'Cihaz çevrimdışı veya veri bekleniyor.',
                style: TextStyle(color: Color(0xFFFF6B35), fontSize: 12),
              ),
            ),
          ]),
        );
      },
    );
  }

  Widget _buildDeviceControlRow(BuildContext context) {
    return Consumer<ClimateProvider>(
      // ignore: unnecessary_underscores
      builder: (_, p, __) => Row(
        children: [
          Expanded(
            child: DeviceControlCard(
              title: 'FAN',
              subtitle: 'Soğutma',
              icon: Icons.air_rounded,
              color: const Color(0xFF00E5FF),
              isRunning: p.fanOn,
              autoActive: p.fanShouldRun,
              autoMode: p.thresholds.autoMode,
              onToggle: (val) => p.toggleFan(val),
              statusLabel: p.current.fanRunning ? 'Çalışıyor' : 'Durdu',
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: DeviceControlCard(
              title: 'ISITICI',
              subtitle: 'Isıtma',
              icon: Icons.local_fire_department_rounded,
              color: const Color(0xFFFF6B35),
              isRunning: p.heaterOn,
              autoActive: p.heaterShouldRun,
              autoMode: p.thresholds.autoMode,
              onToggle: (val) => p.toggleHeater(val),
              statusLabel: p.current.heaterRunning ? 'Çalışıyor' : 'Durdu',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAutoModeCard(BuildContext context) {
    return Consumer<ClimateProvider>(
      builder: (_, p, _) => Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: p.thresholds.autoMode
                ? [
                    
                    const Color(0xFF00E5FF).withValues(alpha:0.10),
                    
                    const Color(0xFF0091EA).withValues(alpha:0.06),
                  ]
                : [
                    const Color(0xFF1C2333),
                    const Color(0xFF161B22),
                  ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: p.thresholds.autoMode
                
                ? const Color(0xFF00E5FF).withValues(alpha:0.35)
                
                : Colors.white.withValues(alpha:0.08),
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: p.thresholds.autoMode
                    
                    ? const Color(0xFF00E5FF).withValues(alpha:0.15)
                    
                    : Colors.white.withValues(alpha:0.06),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.auto_mode_rounded,
                  color: p.thresholds.autoMode
                      ? const Color(0xFF00E5FF)
                      : Colors.white38,
                  size: 24),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Otomatik Kontrol',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      )),
                  Text(
                    p.thresholds.autoMode
                        ? 'Fan & ısıtıcı eşik değerlerine göre çalışır'
                        : 'Manuel mod — cihazları kendiniz kontrol edin',
                    style: const TextStyle(
                        color: Colors.white38, fontSize: 11),
                  ),
                ],
              ),
            ),
            Switch(
              value: p.thresholds.autoMode,
              onChanged: (val) => p.updateThresholds(
                  p.thresholds.copyWith(autoMode: val)),
              
              activeThumbColor: const Color(0xFF00E5FF),
              activeTrackColor:
                  const Color(0xFF00E5FF).withValues(alpha: 0.2),
              inactiveThumbColor: Colors.white24,
              inactiveTrackColor: Colors.white10,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ],
        ),
      ),
    );
  }
}

// ── Temperature Gauge Card ────────────────────────────────────────────────
class _TemperatureGaugeCard extends StatelessWidget {
  const _TemperatureGaugeCard();

  @override
  Widget build(BuildContext context) {
    return Consumer<ClimateProvider>(
      // ignore: unnecessary_underscores
      builder: (_, p, __) {
        final t = p.current.temperature;
        return Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: const Color(0xFF161B22),
            borderRadius: BorderRadius.circular(24),
            
            border: Border.all(color: Colors.white.withValues(alpha:0.08)),
            boxShadow: [
              BoxShadow(
                
                color: p.tempColor.withValues(alpha:0.08),
                blurRadius: 30,
                spreadRadius: 2,
              ),
            ],
          ),
          child: Column(
            children: [
              Text('Oda Sıcaklığı',
                  style: TextStyle(
                    
                    color: Colors.white.withValues(alpha:0.55),
                    fontSize: 13,
                    letterSpacing: 1.0,
                  )),
              const SizedBox(height: 20),
              SizedBox(
                height: 200,
                child: ClimateGauge(
                  temperature: t,
                  minTemp: p.thresholds.minTemp,
                  maxTemp: p.thresholds.maxTemp,
                  color: p.tempColor,
                  status: p.tempStatus,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _chip('↓ ${p.thresholds.minTemp.toStringAsFixed(0)}°C',
                      const Color(0xFF00B4D8)),
                  const SizedBox(width: 12),
                  _chip('↑ ${p.thresholds.maxTemp.toStringAsFixed(0)}°C',
                      const Color(0xFFFF6B35)),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _chip(String label, Color color) => Container(
        padding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          
          color: color.withValues(alpha:0.12),
          borderRadius: BorderRadius.circular(20),
          
          border: Border.all(color: color.withValues(alpha:0.3)),
        ),
        child: Text(label,
            style: TextStyle(
                color: color,
                fontSize: 12,
                fontWeight: FontWeight.w700)),
      );
}

// ══════════════════════════════════════════════════════════════════════════
// زر القائمة — تسجيل الخروج + إغلاق التطبيق
// ══════════════════════════════════════════════════════════════════════════
class _UserMenuButton extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => _showMenu(context),
      child: Container(
        padding: const EdgeInsets.all(9),
        decoration: BoxDecoration(
          
          color: Colors.white.withValues(alpha:0.06),
          borderRadius: BorderRadius.circular(12),
          
          border: Border.all(color: Colors.white.withValues(alpha:0.08)),
        ),
        child: const Icon(Icons.more_vert_rounded,
            color: Colors.white60, size: 20),
      ),
    );
  }

  void _showMenu(BuildContext context) {
    final RenderBox button =
        context.findRenderObject() as RenderBox;
    final RenderBox overlay = Navigator.of(context)
        .overlay!
        .context
        .findRenderObject() as RenderBox;
    final RelativeRect position = RelativeRect.fromRect(
      Rect.fromPoints(
        button.localToGlobal(Offset.zero, ancestor: overlay),
        button.localToGlobal(
            button.size.bottomRight(Offset.zero),
            ancestor: overlay),
      ),
      Offset.zero & overlay.size,
    );

    showMenu<String>(
      context: context,
      position: position,
      color: const Color(0xFF1C2333),
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16)),
      items: [
        // ── تسجيل الخروج ───────────────────────────────────────────────
        PopupMenuItem<String>(
          value: 'logout',
          child: Row(children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                
                color: Colors.red.withValues(alpha:0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.logout_rounded,
                  color: Colors.redAccent, size: 16),
            ),
            const SizedBox(width: 12),
            const Text('Çıkış Yap',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w600)),
          ]),
        ),
        // فاصل
        const PopupMenuDivider(height: 1),
        // ── إغلاق التطبيق ──────────────────────────────────────────────
        PopupMenuItem<String>(
          value: 'exit',
          child: Row(children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                
                color: Colors.orange.withValues(alpha:0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.close_rounded,
                  color: Colors.orange, size: 16),
            ),
            const SizedBox(width: 12),
            const Text('Uygulamayı Kapat',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w600)),
          ]),
        ),
      ],
    ).then((val) async {
      if (val == null) return;
      if (val == 'logout') {
        // تأكيد تسجيل الخروج
        final confirm = await showDialog<bool>(
          // ignore: use_build_context_synchronously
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
                style: TextStyle(
                    color: Colors.white54, fontSize: 14)),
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
          await AuthService().signOut();
        }
      } else if (val == 'exit') {
        // تأكيد إغلاق التطبيق
        final confirm = await showDialog<bool>(
          // ignore: use_build_context_synchronously
          context: context,
          builder: (_) => AlertDialog(
            backgroundColor: const Color(0xFF1C2333),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20)),
            title: const Text('Uygulamayı Kapat',
                style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700)),
            content: const Text(
                'Uygulamayı kapatmak istediğinizden emin misiniz?',
                style: TextStyle(
                    color: Colors.white54, fontSize: 14)),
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
                child: const Text('Kapat'),
              ),
            ],
          ),
        );
        if (confirm == true) {
          SystemNavigator.pop();
        }
      }
    });
  }
}

class _AirQualityCard extends StatelessWidget {
  const _AirQualityCard();

  @override
  Widget build(BuildContext context) {
    return Consumer<ClimateProvider>(
      builder: (_, p, _) {
        final aqi = p.current.airQualityIndex;
        final raw = p.current.gasRaw;
        final percent = (aqi / 100).clamp(0.0, 1.0);

        Color aqiColor;
        String aqiStatus;
        if (aqi <= 35) {
          aqiColor = const Color(0xFF76FF03);
          aqiStatus = 'Temiz / İyi';
        } else if (aqi <= 60) {
          aqiColor = const Color(0xFF00E5FF);
          aqiStatus = 'Orta Kalite';
        } else if (aqi <= 80) {
          aqiColor = const Color(0xFFFFD60A);
          aqiStatus = 'Dikkat';
        } else {
          aqiColor = const Color(0xFFFF5252);
          aqiStatus = 'Kötü / Tehlikeli';
        }

        return Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: const Color(0xFF161B22),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: aqiColor.withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.air_rounded, color: aqiColor, size: 22),
                  ),
                  const SizedBox(width: 14),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'HAVA KALİTESİ VE GAZ (MQ-135)',
                        style: TextStyle(
                          color: Colors.white54,
                          fontSize: 11,
                          letterSpacing: 1.0,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Text(
                            '$aqi',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 26,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Text(
                            '/ 100',
                            style: TextStyle(
                              color: Colors.white38,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.06),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              'Gaz: ${raw.toStringAsFixed(0)} PPM',
                              style: TextStyle(
                                color: aqiColor,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: aqiColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                      border:
                          Border.all(color: aqiColor.withValues(alpha: 0.3)),
                    ),
                    child: Text(
                      aqiStatus,
                      style: TextStyle(
                        color: aqiColor,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              // Animated progress bar
              Stack(
                children: [
                  Container(
                    height: 8,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.07),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 700),
                    height: 8,
                    width: (MediaQuery.of(context).size.width - 80) * percent,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          const Color(0xFF76FF03),
                          aqiColor,
                        ],
                      ),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Ham Sensör: ${raw.toStringAsFixed(0)}',
                    style: const TextStyle(color: Colors.white30, fontSize: 10),
                  ),
                  Text(
                    'Uyarı Eşiği: ${p.settings.gasAlertThreshold.toStringAsFixed(0)}',
                    style: const TextStyle(color: Colors.white30, fontSize: 10),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
