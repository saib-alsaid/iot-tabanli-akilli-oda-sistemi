// screens/analytics_screen.dart
// ignore_for_file: file_names

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/climate_provider.dart';
import '../models/sensor_data.dart';

class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key});
  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  String _range = '24h';

  List<SensorData> _filtered(List<SensorData> all) {
    if (all.isEmpty) return all;
    final now = DateTime.now();
    Duration dur;
    switch (_range) {
      case '1h':
        dur = const Duration(hours: 1);
        break;
      case '7d':
        dur = const Duration(days: 7);
        break;
      default:
        dur = const Duration(hours: 24);
    }
    final cutoff = now.subtract(dur);
    return all.where((d) => d.timestamp.isAfter(cutoff)).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0D1117),
      body: SafeArea(
        child: Column(
          children: [
            _header(),
            Expanded(
              child: Consumer<ClimateProvider>(
                builder: (_, p, child) {
                  final filtered = _filtered(p.history);
                  return SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                    child: Column(
                      children: [
                        _StatsRow(provider: p),
                        const SizedBox(height: 16),
                        // Range selector
                        _RangeSelector(
                          selected: _range,
                          onChanged: (r) => setState(() => _range = r),
                        ),
                        const SizedBox(height: 16),
                        _ChartCard(
                          title: 'Sıcaklık Geçmişi',
                          unit: '°C',
                          color: const Color(0xFFFF6B35),
                          history: filtered,
                          extractor: (d) => d.temperature,
                          minY: 10,
                          maxY: 45,
                          thresholdMin: p.thresholds.minTemp,
                          thresholdMax: p.thresholds.maxTemp,
                        ),
                        const SizedBox(height: 16),
                        _ChartCard(
                          title: 'Nem Geçmişi',
                          unit: '%',
                          color: const Color(0xFF00B4D8),
                          history: filtered,
                          extractor: (d) => d.humidity,
                          minY: 0,
                          maxY: 100,
                          thresholdMin: p.thresholds.minHumidity,
                          thresholdMax: p.thresholds.maxHumidity,
                        ),
                        const SizedBox(height: 16),
                        _ChartCard(
                          title: 'Hava Kalitesi İndeksi',
                          unit: '',
                          color: const Color(0xFF76FF03),
                          history: filtered,
                          extractor: (d) => d.airQualityIndex.toDouble(),
                          minY: 0,
                          maxY: 100,
                          thresholdMin: 50,
                          thresholdMax: 70,
                          showAqiColors: true,
                        ),
                        const SizedBox(height: 20),
                        _EnergyCard(
                          stats: p.energyStats,
                          settings: p.settings,
                        ),
                        const SizedBox(height: 20),
                        _DeviceRuntimeCard(history: filtered),
                        const SizedBox(height: 20),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header() => Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
        child: Row(
          children: [
            const Expanded(
              child: Text(
                'Analiz',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFF00E5FF).withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                    color: const Color(0xFF00E5FF).withValues(alpha: 0.3)),
              ),
              child: const Text(
                '● Canlı',
                style: TextStyle(
                  color: Color(0xFF00E5FF),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      );
}

// ── Range Selector ────────────────────────────────────────────────────────
class _RangeSelector extends StatelessWidget {
  final String selected;
  final ValueChanged<String> onChanged;
  const _RangeSelector(
      {required this.selected, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final options = [('1s', '1h'), ('24s', '24h'), ('7g', '7d')];
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: options.map((o) {
        final active = selected == o.$2;
        return GestureDetector(
          onTap: () => onChanged(o.$2),
          child: Container(
            margin: const EdgeInsets.only(left: 6),
            padding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: active
                  ? const Color(0xFF00E5FF).withValues(alpha: 0.15)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                  color: active
                      ? const Color(0xFF00E5FF).withValues(alpha: 0.5)
                      : Colors.white.withValues(alpha: 0.1)),
            ),
            child: Text(
              o.$1,
              style: TextStyle(
                  color: active
                      ? const Color(0xFF00E5FF)
                      : Colors.white38,
                  fontSize: 12,
                  fontWeight: FontWeight.w700),
            ),
          ),
        );
      }).toList(),
    );
  }
}

// ── Stats Row ─────────────────────────────────────────────────────────────
class _StatsRow extends StatelessWidget {
  final ClimateProvider provider;
  const _StatsRow({required this.provider});

  @override
  Widget build(BuildContext context) {
    final d = provider.current;
    return Row(
      children: [
        _StatCard(
          label: 'Sıcaklık',
          value: '${d.temperature.toStringAsFixed(1)}°C',
          color: provider.tempColor,
          icon: Icons.thermostat_rounded,
          sub: provider.tempStatus,
        ),
        const SizedBox(width: 12),
        _StatCard(
          label: 'Nem',
          value: '${d.humidity.toStringAsFixed(0)}%',
          color: const Color(0xFF00B4D8),
          icon: Icons.water_drop_rounded,
          sub: provider.humidityStatus,
        ),
        const SizedBox(width: 12),
        _StatCard(
          label: 'Hava Kalitesi',
          value: '${d.airQualityIndex}',
          color: _aqiColor(d.airQualityIndex),
          icon: Icons.air_rounded,
          sub: _aqiLabel(d.airQualityIndex),
        ),
      ],
    );
  }

  static Color _aqiColor(int v) {
    if (v < 50) return const Color(0xFF76FF03);
    if (v <= 70) return const Color(0xFFFF6B35);
    return Colors.red;
  }

  static String _aqiLabel(int v) {
    if (v < 50) return 'İyi';
    if (v <= 70) return 'Orta';
    return 'Kötü';
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  final IconData icon;
  final String sub;
  const _StatCard(
      {required this.label,
      required this.value,
      required this.color,
      required this.icon,
      required this.sub});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFF161B22),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.25)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 18),
            const SizedBox(height: 8),
            Text(value,
                style: TextStyle(
                    color: color,
                    fontSize: 20,
                    fontWeight: FontWeight.w800)),
            Text(label,
                style: const TextStyle(
                    color: Colors.white38, fontSize: 10)),
            Text(sub,
                style: TextStyle(
                    color: color.withValues(alpha: 0.7), fontSize: 10)),
          ],
        ),
      ),
    );
  }
}

// ── Chart Card with threshold lines ──────────────────────────────────────
class _ChartCard extends StatelessWidget {
  final String title;
  final String unit;
  final Color color;
  final List<SensorData> history;
  final double Function(SensorData) extractor;
  final double minY;
  final double maxY;
  final double thresholdMin;
  final double thresholdMax;
  final bool showAqiColors;

  const _ChartCard({
    required this.title,
    required this.unit,
    required this.color,
    required this.history,
    required this.extractor,
    required this.minY,
    required this.maxY,
    required this.thresholdMin,
    required this.thresholdMax,
    this.showAqiColors = false,
  });

  @override
  Widget build(BuildContext context) {
    final values = history.map(extractor).toList();
    final current = values.isNotEmpty ? values.last : 0.0;
    final avg = values.isNotEmpty
        ? values.reduce((a, b) => a + b) / values.length
        : 0.0;
    final minVal = values.isNotEmpty
        ? values.reduce((a, b) => a < b ? a : b)
        : 0.0;
    final maxVal = values.isNotEmpty
        ? values.reduce((a, b) => a > b ? a : b)
        : 0.0;

    // AQI-specific color
    Color displayColor = color;
    if (showAqiColors) {
      final v = current.toInt();
      if (v < 50) {
        displayColor = const Color(0xFF76FF03);
      } else if (v <= 70) {
        displayColor = const Color(0xFFFF6B35);
      } else {
        displayColor = Colors.red;
      }
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF161B22),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(title,
                  style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 14,
                      fontWeight: FontWeight.w700)),
              const Spacer(),
              if (history.isEmpty)
                const Text('—',
                    style: TextStyle(color: Colors.white38, fontSize: 14))
              else
                Text(
                  '${current.toStringAsFixed(1)} $unit',
                  style: TextStyle(
                      color: displayColor,
                      fontSize: 18,
                      fontWeight: FontWeight.w800),
                ),
            ],
          ),
          const SizedBox(height: 4),
          if (history.isNotEmpty)
            Row(
              children: [
                _mini('Ort.', '${avg.toStringAsFixed(1)}$unit'),
                const SizedBox(width: 14),
                _mini('Min', '${minVal.toStringAsFixed(1)}$unit'),
                const SizedBox(width: 14),
                _mini('Max', '${maxVal.toStringAsFixed(1)}$unit'),
              ],
            ),
          const SizedBox(height: 16),
          SizedBox(
            height: 100,
            child: values.length < 2
                ? const Center(
                    child: Text(
                      'Veri toplanıyor…',
                      style: TextStyle(
                          color: Colors.white24, fontSize: 12),
                    ),
                  )
                : CustomPaint(
                    size: const Size(double.infinity, 100),
                    painter: _SparkPainter(
                      values: values,
                      color: displayColor,
                      rangeMin: minY,
                      rangeMax: maxY,
                      threshMin: thresholdMin,
                      threshMax: thresholdMax,
                    ),
                  ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _thresholdLegend(
                  '↓ ${thresholdMin.toStringAsFixed(0)}$unit',
                  const Color(0xFF00B4D8)),
              const SizedBox(width: 14),
              _thresholdLegend(
                  '↑ ${thresholdMax.toStringAsFixed(0)}$unit',
                  const Color(0xFFFF6B35)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _mini(String label, String val) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style:
                  const TextStyle(color: Colors.white30, fontSize: 10)),
          Text(val,
              style: const TextStyle(
                  color: Colors.white54,
                  fontSize: 12,
                  fontWeight: FontWeight.w600)),
        ],
      );

  Widget _thresholdLegend(String label, Color c) => Row(
        children: [
          Container(
              width: 20,
              height: 1.5,
              decoration: BoxDecoration(
                  color: c.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(1))),
          const SizedBox(width: 6),
          Text(label,
              style: TextStyle(
                  color: c.withValues(alpha: 0.8), fontSize: 11)),
        ],
      );
}

class _SparkPainter extends CustomPainter {
  final List<double> values;
  final Color color;
  final double rangeMin;
  final double rangeMax;
  final double threshMin;
  final double threshMax;

  _SparkPainter({
    required this.values,
    required this.color,
    required this.rangeMin,
    required this.rangeMax,
    required this.threshMin,
    required this.threshMax,
  });

  double _y(double v, double h) =>
      h - h * ((v - rangeMin) / (rangeMax - rangeMin)).clamp(0.0, 1.0);

  @override
  void paint(Canvas canvas, Size size) {
    final minY = _y(threshMin, size.height);
    final maxY = _y(threshMax, size.height);
    canvas.drawRect(
      Rect.fromLTRB(0, maxY, size.width, minY),
      Paint()
        ..color = const Color(0xFF76FF03).withValues(alpha: 0.05),
    );

    _dashLine(canvas, Offset(0, minY), Offset(size.width, minY),
        const Color(0xFF00B4D8).withValues(alpha: 0.6));
    _dashLine(canvas, Offset(0, maxY), Offset(size.width, maxY),
        const Color(0xFFFF6B35).withValues(alpha: 0.6));

    final path = Path();
    final fill = Path();
    for (int i = 0; i < values.length; i++) {
      final x = size.width * i / (values.length - 1);
      final y = _y(values[i], size.height);
      if (i == 0) {
        path.moveTo(x, y);
        fill.moveTo(x, size.height);
        fill.lineTo(x, y);
      } else {
        path.lineTo(x, y);
        fill.lineTo(x, y);
      }
    }
    fill.lineTo(size.width, size.height);
    fill.close();

    canvas.drawPath(
        fill,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              color.withValues(alpha: 0.22),
              color.withValues(alpha: 0.0)
            ],
          ).createShader(Rect.fromLTWH(0, 0, size.width, size.height))
          ..style = PaintingStyle.fill);

    canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..strokeWidth = 2.0
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round);

    final lx = size.width;
    final ly = _y(values.last, size.height);
    canvas.drawCircle(Offset(lx, ly), 4,
        Paint()
          ..color = color
          ..style = PaintingStyle.fill);
    canvas.drawCircle(
        Offset(lx, ly),
        4,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.5)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5);
  }

  void _dashLine(Canvas c, Offset p1, Offset p2, Color color) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.2;
    const dashWidth = 6.0;
    const gap = 4.0;
    double x = p1.dx;
    while (x < p2.dx) {
      c.drawLine(Offset(x, p1.dy),
          Offset((x + dashWidth).clamp(0, p2.dx), p1.dy), paint);
      x += dashWidth + gap;
    }
  }

  @override
  bool shouldRepaint(_SparkPainter old) => old.values != values;
}

// ── Energy Card ───────────────────────────────────────────────────────────
class _EnergyCard extends StatelessWidget {
  final Map<String, dynamic> stats;
  final ClimateSettings settings;
  const _EnergyCard({required this.stats, required this.settings});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            const Color(0xFFFFD60A).withValues(alpha: 0.10),
            const Color(0xFF161B22),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
            color: const Color(0xFFFFD60A).withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.bolt_rounded,
                  color: Color(0xFFFFD60A), size: 20),
              const SizedBox(width: 8),
              const Text(
                'TAHMİNİ ENERJİ TÜKETİMİ (Bugün)',
                style: TextStyle(
                  color: Color(0xFFFFD60A),
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.2,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _energyItem(
                  'Fan',
                  '${stats['fanMinutes'] ?? 0} dk',
                  '${stats['fanWh'] ?? '0.0'} Wh',
                  const Color(0xFF00E5FF)),
              const SizedBox(width: 16),
              _energyItem(
                  'Isıtıcı',
                  '${stats['heaterMinutes'] ?? 0} dk',
                  '${stats['heaterWh'] ?? '0.0'} Wh',
                  const Color(0xFFFF6B35)),
              const SizedBox(width: 16),
              _energyItem(
                  'Maliyet',
                  '${stats['totalWh'] ?? '0.0'} Wh',
                  '${stats['costTL'] ?? '0.00'} ₺',
                  const Color(0xFFFFD60A)),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Fan: ${settings.fanPowerW.toStringAsFixed(0)}W  •  '
            'Isıtıcı: ${settings.heaterPowerW.toStringAsFixed(0)}W  •  '
            '${settings.electricityPriceTLPerKwh.toStringAsFixed(2)} ₺/kWh',
            style: const TextStyle(color: Colors.white24, fontSize: 10),
          ),
        ],
      ),
    );
  }

  Widget _energyItem(String label, String time, String energy, Color c) =>
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style: TextStyle(
                    color: c.withValues(alpha: 0.7), fontSize: 11)),
            if (time != '—')
              Text(time,
                  style: const TextStyle(
                      color: Colors.white54, fontSize: 12)),
            Text(energy,
                style: TextStyle(
                    color: c,
                    fontSize: 15,
                    fontWeight: FontWeight.w800)),
          ],
        ),
      );
}

// ── Device Runtime Card ───────────────────────────────────────────────────
class _DeviceRuntimeCard extends StatelessWidget {
  final List<SensorData> history;
  const _DeviceRuntimeCard({required this.history});

  @override
  Widget build(BuildContext context) {
    if (history.isEmpty) return const SizedBox.shrink();

    final fanOn = history.where((d) => d.fanRunning).length;
    final heaterOn = history.where((d) => d.heaterRunning).length;
    final total = history.length;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF161B22),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'CİHAZ ÇALIŞMA SÜRESİ (Oturum)',
            style: TextStyle(
              color: Colors.white38,
              fontSize: 10,
              letterSpacing: 1.3,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 16),
          _runtimeBar('Fan', fanOn, total, const Color(0xFF00E5FF)),
          const SizedBox(height: 12),
          _runtimeBar(
              'Isıtıcı', heaterOn, total, const Color(0xFFFF6B35)),
        ],
      ),
    );
  }

  Widget _runtimeBar(String label, int on, int total, Color c) {
    final pct = total == 0 ? 0.0 : on / total;
    return Column(
      children: [
        Row(
          children: [
            Text(label,
                style: const TextStyle(
                    color: Colors.white60, fontSize: 13)),
            const Spacer(),
            Text('${(pct * 100).toStringAsFixed(0)}%',
                style: TextStyle(
                    color: c,
                    fontSize: 13,
                    fontWeight: FontWeight.w700)),
          ],
        ),
        const SizedBox(height: 6),
        Stack(
          children: [
            Container(
                height: 7,
                decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.07),
                    borderRadius: BorderRadius.circular(4))),
            AnimatedFractionallySizedBox(
              duration: const Duration(milliseconds: 800),
              widthFactor: pct,
              child: Container(
                height: 7,
                decoration: BoxDecoration(
                  color: c,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
