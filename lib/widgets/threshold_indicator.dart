// widgets/threshold_indicator.dart
// Threshold status indicator — extracted from humidity_card.dart.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/climate_provider.dart';

class ThresholdIndicator extends StatelessWidget {
  const ThresholdIndicator({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<ClimateProvider>(
      builder: (_, p, _) {
        final t = p.current.temperature;
        final items = [
          _Item(
            label: 'Isıtıcı Devreye Giriş',
            value: '< ${p.thresholds.minTemp.toStringAsFixed(0)}°C',
            icon: Icons.local_fire_department_rounded,
            color: const Color(0xFFFF6B35),
            active: t < p.thresholds.minTemp,
          ),
          _Item(
            label: 'Konfor Bölgesi',
            value:
                '${p.thresholds.minTemp.toStringAsFixed(0)}–${p.thresholds.maxTemp.toStringAsFixed(0)}°C',
            icon: Icons.check_circle_rounded,
            color: const Color(0xFF76FF03),
            active: t >= p.thresholds.minTemp && t <= p.thresholds.maxTemp,
          ),
          _Item(
            label: 'Fan Devreye Giriş',
            value: '> ${p.thresholds.maxTemp.toStringAsFixed(0)}°C',
            icon: Icons.air_rounded,
            color: const Color(0xFF00E5FF),
            active: t > p.thresholds.maxTemp,
          ),
          _Item(
            label: 'Hava Kalitesi / Gaz Eşiği',
            value: '> ${p.settings.gasAlertThreshold.toStringAsFixed(0)} AQI',
            icon: Icons.sensors_rounded,
            color: const Color(0xFFFFD60A),
            active: p.current.airQualityIndex > p.settings.gasAlertThreshold,
          ),
        ];

        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF161B22),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: Text(
                  'EŞİK DURUMU',
                  style: TextStyle(
                    color: Colors.white38,
                    fontSize: 10,
                    letterSpacing: 1.4,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              ...items.map((item) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 300),
                          padding: const EdgeInsets.all(7),
                          decoration: BoxDecoration(
                            color: item.active
                                ? item.color.withValues(alpha: 0.18)
                                : Colors.white.withValues(alpha: 0.04),
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: Icon(
                            item.icon,
                            color: item.active ? item.color : Colors.white70,
                            size: 16,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            item.label,
                            style: TextStyle(
                              color: item.active
                                  ? Colors.white70
                                  : Colors.white38,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 9, vertical: 4),
                          decoration: BoxDecoration(
                            color: item.active
                                ? item.color.withValues(alpha: 0.12)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            item.value,
                            style: TextStyle(
                              color: item.active ? item.color : Colors.white24,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )),
            ],
          ),
        );
      },
    );
  }
}

class _Item {
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final bool active;
  const _Item({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    required this.active,
  });
}
