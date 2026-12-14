// widgets/humidity_card.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/climate_provider.dart';

class HumidityCard extends StatelessWidget {
  const HumidityCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<ClimateProvider>(
      builder: (_, p, _) {
        final h = p.current.humidity;
        final percent = (h / 100).clamp(0.0, 1.0);
        final isOptimal = h >= p.thresholds.minHumidity &&
            h <= p.thresholds.maxHumidity;
        const optColor = Color(0xFF00B4D8);
        final barColor = isOptimal ? optColor : const Color(0xFFFF6B35);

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
                      color: optColor.withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.water_drop_rounded,
                        color: optColor, size: 22),
                  ),
                  const SizedBox(width: 14),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('NEM',
                          style: TextStyle(
                              color: Colors.white54,
                              fontSize: 11,
                              letterSpacing: 1.0)),
                      Text(
                        '${h.toStringAsFixed(0)}%',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: barColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                      border:
                          Border.all(color: barColor.withValues(alpha: 0.3)),
                    ),
                    child: Text(
                      p.humidityStatus,
                      style: TextStyle(
                        color: barColor,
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
                    width: (MediaQuery.of(context).size.width - 80) *
                        percent,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          const Color(0xFF00B4D8),
                          barColor,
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
                      'Min: ${p.thresholds.minHumidity.toStringAsFixed(0)}%',
                      style: const TextStyle(
                          color: Colors.white30, fontSize: 10)),
                  Text(
                      'Max: ${p.thresholds.maxHumidity.toStringAsFixed(0)}%',
                      style: const TextStyle(
                          color: Colors.white30, fontSize: 10)),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
