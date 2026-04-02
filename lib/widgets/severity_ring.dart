// lib/widgets/severity_ring.dart
// ─────────────────────────────────────────────────────────────
// Animated circular distance ring (matches HomeScreen §5.3.1)
// Pulses on high-severity detections

import 'package:flutter/material.dart';
import '../models/obstacle.dart';
import '../theme/app_theme.dart';

class SeverityRing extends StatefulWidget {
  final ObstacleData? obstacle;
  final double size;

  const SeverityRing({super.key, this.obstacle, this.size = 220});

  @override
  State<SeverityRing> createState() => _SeverityRingState();
}

class _SeverityRingState extends State<SeverityRing>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulse;
  late Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _scale = Tween(begin: 1.0, end: 1.06).animate(
      CurvedAnimation(parent: _pulse, curve: Curves.easeInOut),
    );
  }

  @override
  void didUpdateWidget(SeverityRing old) {
    super.didUpdateWidget(old);
    if (widget.obstacle?.severity == Severity.high) {
      _pulse.repeat(reverse: true);
    } else {
      _pulse.stop();
      _pulse.animateTo(0);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final obs      = widget.obstacle;
    final severity = obs?.severity ?? Severity.unknown;
    final color    = severityColor(severity);
    final distance = obs?.distance;

    return ScaleTransition(
      scale: _scale,
      child: Container(
        width:  widget.size,
        height: widget.size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: severityBackground(severity),
          border: Border.all(color: color, width: 3),
          boxShadow: [
            BoxShadow(
              color: color.withOpacity(0.35),
              blurRadius: 32,
              spreadRadius: 4,
            ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              distance != null ? '$distance' : '--',
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 56,
                fontWeight: FontWeight.w700,
                color: color,
                height: 1.0,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'centimeters',
              style: TextStyle(
                fontSize: 13,
                color: color.withOpacity(0.7),
                letterSpacing: 1.5,
              ),
            ),
            if (obs != null) ...[
              const SizedBox(height: 12),
              _DirectionBadge(obs.direction, color),
            ]
          ],
        ),
      ),
    );
  }
}

class _DirectionBadge extends StatelessWidget {
  final Direction direction;
  final Color color;
  const _DirectionBadge(this.direction, this.color);

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(_dirIcon(), color: color, size: 16),
        const SizedBox(width: 4),
        Text(
          direction.name.toUpperCase(),
          style: TextStyle(
            color: color,
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.5,
          ),
        ),
      ],
    );
  }

  IconData _dirIcon() {
    switch (direction) {
      case Direction.left:   return Icons.arrow_back_rounded;
      case Direction.right:  return Icons.arrow_forward_rounded;
      case Direction.center: return Icons.arrow_upward_rounded;
    }
  }
}
