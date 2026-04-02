// lib/screens/home_screen.dart
// ─────────────────────────────────────────────────────────────
// Main dashboard (matches HomeScreen §5.3.1)

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/obstacle.dart';
import '../providers/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/severity_ring.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final obs   = state.obstacle;
    final sev   = obs?.severity ?? Severity.unknown;
    final color = severityColor(sev);
    final label = severityLabel(sev);

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Header ────────────────────────────────────────
              Row(
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('EyeSpark', style: Theme.of(context).textTheme.titleLarge),
                      Text('Obstacle Detection', style: Theme.of(context).textTheme.bodyMedium),
                    ],
                  ),
                  const Spacer(),
                  // Connection dot
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 400),
                    width: 10, height: 10,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: state.connected ? AppColors.safe : AppColors.danger,
                      boxShadow: [
                        BoxShadow(
                          color: (state.connected ? AppColors.safe : AppColors.danger).withOpacity(0.5),
                          blurRadius: 6, spreadRadius: 1,
                        )
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    state.connected ? (state.deviceName ?? 'Connected') : 'Not connected',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),

              const SizedBox(height: 32),

              // ── Distance ring (centered) ──────────────────────
              Center(child: SeverityRing(obstacle: obs)),

              const SizedBox(height: 24),

              // ── Status banner ─────────────────────────────────
              if (obs != null)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 20),
                  decoration: BoxDecoration(
                    color: severityBackground(sev),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: color.withOpacity(0.4), width: 1),
                  ),
                  child: Row(
                    children: [
                      Icon(_severityIcon(sev), color: color, size: 22),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(label,
                              style: TextStyle(color: color, fontSize: 13,
                                fontWeight: FontWeight.w700, letterSpacing: 1.5)),
                            Text(_bannerMessage(obs),
                              style: Theme.of(context).textTheme.bodyMedium),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: () => context.read<AppState>().clearObstacle(),
                        child: Text('Clear', style: TextStyle(color: color, fontSize: 13)),
                      )
                    ],
                  ),
                ),

              const SizedBox(height: 32),

              // ── Test controls ─────────────────────────────────
              Text('Test Controls', style: Theme.of(context).textTheme.bodySmall?.copyWith(
                letterSpacing: 1.2, fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              Row(
                children: [
                  _TestButton('Close\n20cm', AppColors.danger,
                    () => context.read<AppState>().simulateDetection(20, Direction.center)),
                  const SizedBox(width: 10),
                  _TestButton('Medium\n55cm', AppColors.caution,
                    () => context.read<AppState>().simulateDetection(55, Direction.left)),
                  const SizedBox(width: 10),
                  _TestButton('Far\n120cm', AppColors.safe,
                    () => context.read<AppState>().simulateDetection(120, Direction.right)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  IconData _severityIcon(Severity s) {
    switch (s) {
      case Severity.high:   return Icons.warning_rounded;
      case Severity.medium: return Icons.info_rounded;
      case Severity.low:    return Icons.check_circle_rounded;
      default:              return Icons.radar;
    }
  }

  String _bannerMessage(ObstacleData obs) {
    switch (obs.severity) {
      case Severity.high:   return 'Immediate danger — stop and navigate around';
      case Severity.medium: return 'Obstacle detected — proceed with caution';
      case Severity.low:    return 'Path is clear — safe to continue';
      default:              return 'Monitoring...';
    }
  }
}

class _TestButton extends StatelessWidget {
  final String label;
  final Color color;
  final VoidCallback onTap;
  const _TestButton(this.label, this.color, this.onTap);

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            color: color.withOpacity(0.12),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color.withOpacity(0.3)),
          ),
          child: Text(label,
            textAlign: TextAlign.center,
            style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600, height: 1.5),
          ),
        ),
      ),
    );
  }
}
