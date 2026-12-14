// widgets/device_control_card.dart
import 'package:flutter/material.dart';

class DeviceControlCard extends StatefulWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final bool isRunning;
  final bool autoActive;
  final bool autoMode;
  final Function(bool) onToggle;
  final String statusLabel;

  const DeviceControlCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.isRunning,
    required this.autoActive,
    required this.autoMode,
    required this.onToggle,
    required this.statusLabel,
  });

  @override
  State<DeviceControlCard> createState() => _DeviceControlCardState();
}

class _DeviceControlCardState extends State<DeviceControlCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _spin;

  @override
  void initState() {
    super.initState();
    _spin = AnimationController(
        vsync: this, duration: const Duration(seconds: 3));
    if (widget.isRunning) _spin.repeat();
  }

  @override
  void didUpdateWidget(DeviceControlCard old) {
    super.didUpdateWidget(old);
    if (widget.isRunning && !_spin.isAnimating) {
      _spin.repeat();
    } else if (!widget.isRunning && _spin.isAnimating) {
      _spin.stop();
    }
  }

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF161B22),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: widget.isRunning
              
              ? widget.color.withValues(alpha:0.50)
              
              : Colors.white.withValues(alpha:0.08),
          width: 1.3,
        ),
        boxShadow: widget.isRunning
            ? [
                BoxShadow(
                  
                  color: widget.color.withValues(alpha:0.18),
                  blurRadius: 20,
                  spreadRadius: 2,
                )
              ]
            : [],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AnimatedBuilder(
                animation: _spin,
                builder: (_, child) => Transform.rotate(
                  angle: widget.isRunning ? _spin.value * 2 * 3.14159 : 0.0,
                  child: child,
                ),
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    
                    color: widget.color.withValues(alpha:widget.isRunning ? 0.18 : 0.07),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    widget.icon,
                    
                    color: widget.isRunning ? widget.color : widget.color.withValues(alpha:0.4),
                    size: 24,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(widget.title,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5)),
                  Text(widget.subtitle,
                      style: const TextStyle(color: Colors.white38, fontSize: 11)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 18),
          AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              
              color: widget.isRunning ? widget.color.withValues(alpha:0.14) : Colors.white.withValues(alpha:0.06),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: widget.isRunning ? widget.color : Colors.white24,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  widget.statusLabel,
                  style: TextStyle(
                    color: widget.isRunning ? widget.color : Colors.white30,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (widget.autoMode)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                widget.autoActive ? '⚡ Otomatik aktif' : 'Oto. bekleniyor',
                style: TextStyle(
                  
                  color: widget.autoActive ? widget.color.withValues(alpha:0.8) : Colors.white24,
                  fontSize: 10,
                ),
              ),
            ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                widget.autoMode ? 'Manuel' : 'Kontrol',
                style: const TextStyle(color: Colors.white38, fontSize: 11),
              ),
              // ✅ Switch بسيط — بدون أي state محلي
              Switch(
                value: widget.isRunning,
                onChanged: widget.autoMode ? null : widget.onToggle,
                activeThumbColor: widget.color,
                
                activeTrackColor: widget.color.withValues(alpha:0.2),
                inactiveThumbColor: Colors.white24,
                inactiveTrackColor: Colors.white10,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ],
          ),
        ],
      ),
    );
  }
}