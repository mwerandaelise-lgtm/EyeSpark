// lib/screens/other_screens.dart
// History, Connection, and Settings screens
// ─────────────────────────────────────────────────────────────

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_reactive_ble/flutter_reactive_ble.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import '../models/obstacle.dart';
import '../providers/app_state.dart';
import '../services/bluetooth_service.dart';
import '../theme/app_theme.dart';

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state   = context.watch<AppState>();
    final history = state.history;
    final highCount   = history.where((r) => r.severity == Severity.high).length;
    final mediumCount = history.where((r) => r.severity == Severity.medium).length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('History'),
        actions: [
          if (history.isNotEmpty)
            TextButton(
              onPressed: () => context.read<AppState>().clearHistory(),
              child: const Text('Clear', style: TextStyle(color: AppColors.danger)),
            ),
        ],
      ),
      body: history.isEmpty
          ? const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.history_rounded, size: 48, color: AppColors.textMuted),
            SizedBox(height: 12),
            Text('No detections yet', style: TextStyle(color: AppColors.textMuted)),
          ],
        ),
      )
          : Column(
        children: [
          // Stats row
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(children: [
              _StatChip('Total',  '${history.length}', AppColors.primary),
              const SizedBox(width: 10),
              _StatChip('Danger', '$highCount',   AppColors.danger),
              const SizedBox(width: 10),
              _StatChip('Caution','$mediumCount', AppColors.caution),
            ]),
          ),
          // Record list
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: history.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (_, i) {
                final r = history[i];
                final color = severityColor(r.severity);
                return Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.card,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.cardBorder),
                  ),
                  child: Row(children: [
                    Icon(_dirIcon(r.direction), color: color, size: 20),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${r.distance} cm — ${r.direction.name}',
                            style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w600)),
                        Text(_timeAgo(r.timestamp),
                            style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
                      ]),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: color.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(severityLabel(r.severity),
                          style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1)),
                    ),
                  ]),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  IconData _dirIcon(Direction d) {
    switch (d) {
      case Direction.left:   return Icons.arrow_back_rounded;
      case Direction.right:  return Icons.arrow_forward_rounded;
      case Direction.center: return Icons.arrow_upward_rounded;
    }
  }

  String _timeAgo(DateTime t) {
    final diff = DateTime.now().difference(t);
    if (diff.inSeconds < 60)  return '${diff.inSeconds}s ago';
    if (diff.inMinutes < 60)  return '${diff.inMinutes}m ago';
    return '${diff.inHours}h ago';
  }
}

class _StatChip extends StatelessWidget {
  final String label, value;
  final Color color;
  const _StatChip(this.label, this.value, this.color);

  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withOpacity(0.25)),
      ),
      child: Column(children: [
        Text(value, style: TextStyle(color: color, fontSize: 22, fontWeight: FontWeight.w700)),
        const SizedBox(height: 2),
        Text(label, style: const TextStyle(color: AppColors.textMuted, fontSize: 11)),
      ]),
    ),
  );
}


// ═══════════════════════════════════════════════════════════════
// CONNECTION SCREEN — Real BLE scanning with flutter_reactive_ble
// ═══════════════════════════════════════════════════════════════

class ConnectionScreen extends StatefulWidget {
  const ConnectionScreen({super.key});
  @override State<ConnectionScreen> createState() => _ConnectionScreenState();
}

class _ConnectionScreenState extends State<ConnectionScreen> {
  // Use the single app-level BLE service — never create a local instance.
  // The service is provided in main.dart and lives for the full app lifetime,
  // so its notification subscriptions survive tab switches and rebuilds.
  EyeSparkBluetooth get _ble => context.read<EyeSparkBluetooth>();

  bool _scanning   = false;
  bool _connecting = false;
  String? _connectingId;

  // Deduplicated map of deviceId → DiscoveredDevice
  final Map<String, DiscoveredDevice> _found = {};
  StreamSubscription<DiscoveredDevice>? _scanSub;

  @override
  void initState() {
    super.initState();
  }

  @override
  void dispose() {
    _scanSub?.cancel();
    super.dispose();
  }

  // ── Request permissions then start scan ──────────────────────
  Future<void> _startScan() async {
    // Request permissions silently — if already granted this is instant
    await [
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
      Permission.locationWhenInUse,
    ].request();

    if (!mounted) return;

    setState(() { _scanning = true; _found.clear(); });

    _scanSub = _ble.scanDevices().listen(
          (device) {
        if (!mounted) return;
        setState(() => _found[device.id] = device);
      },
      onError: (_) {
        if (mounted) setState(() => _scanning = false);
      },
      onDone: () {
        if (mounted) setState(() => _scanning = false);
      },
    );

    // Auto-stop after 10 seconds
    Future.delayed(const Duration(seconds: 10), _stopScan);
  }

  void _stopScan() {
    _scanSub?.cancel();
    if (mounted) setState(() => _scanning = false);
  }

  // ── Connect to selected device ────────────────────────────────
  Future<void> _connect(DiscoveredDevice device) async {
    _stopScan();
    setState(() { _connecting = true; _connectingId = device.id; });
    final ok = await _ble.connectTo(device);
    if (mounted) setState(() { _connecting = false; _connectingId = null; });
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Connection failed. Is the ESP32 powered on?'),
            backgroundColor: AppColors.danger),
      );
    }
  }

  Future<void> _disconnect() async {
    await _ble.disconnect();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final devices = _found.values.toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Connection')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Status card ──────────────────────────────────────
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: state.connected
                    ? AppColors.safe.withOpacity(0.1) : AppColors.card,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                    color: state.connected
                        ? AppColors.safe.withOpacity(0.4) : AppColors.cardBorder),
              ),
              child: Row(children: [
                Container(
                  width: 44, height: 44,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: (state.connected ? AppColors.safe : AppColors.textMuted).withOpacity(0.15),
                  ),
                  child: Icon(
                      state.connected ? Icons.bluetooth_connected_rounded : Icons.bluetooth_disabled_rounded,
                      color: state.connected ? AppColors.safe : AppColors.textMuted, size: 22),
                ),
                const SizedBox(width: 16),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(
                    state.connected ? 'Connected via BLE' : 'Not connected',
                    style: TextStyle(
                        color: state.connected ? AppColors.safe : AppColors.textPrimary,
                        fontWeight: FontWeight.w600, fontSize: 16),
                  ),
                  Text(
                    state.connected
                        ? (state.deviceName ?? 'EyeSpark')
                        : 'No device paired',
                    style: const TextStyle(color: AppColors.textMuted, fontSize: 13),
                  ),
                ])),
                if (state.connected)
                  TextButton(
                    onPressed: _disconnect,
                    child: const Text('Disconnect', style: TextStyle(color: AppColors.danger)),
                  ),
              ]),
            ),

            const SizedBox(height: 24),

            // ── Scan button ──────────────────────────────────────
            if (!state.connected)
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton.icon(
                  onPressed: _scanning ? _stopScan : () => _startScan(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _scanning ? AppColors.cardBorder : AppColors.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  icon: _scanning
                      ? const SizedBox(width: 18, height: 18,
                      child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                      : const Icon(Icons.bluetooth_searching_rounded),
                  label: Text(_scanning ? 'Scanning... (tap to stop)' : 'Scan for BLE Devices'),
                ),
              ),

            // ── Found devices ────────────────────────────────────
            if (devices.isNotEmpty) ...[
              const SizedBox(height: 20),
              Text(
                'NEARBY DEVICES',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(letterSpacing: 1.5),
              ),
              const SizedBox(height: 10),
              ...devices.map((device) {
                final isThisConnecting = _connecting && _connectingId == device.id;
                final name = device.name.isEmpty ? 'Unknown' : device.name;
                final rssi = '${device.rssi} dBm';
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.card,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.cardBorder),
                  ),
                  child: Row(children: [
                    Container(
                      width: 36, height: 36,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.primary.withOpacity(0.15),
                      ),
                      child: const Icon(Icons.sensors_rounded, color: AppColors.primary, size: 18),
                    ),
                    const SizedBox(width: 12),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(name,
                          style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w600)),
                      Text(rssi,
                          style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
                    ])),
                    SizedBox(
                      height: 36,
                      child: ElevatedButton(
                        onPressed: (_connecting || state.connected) ? null : () => _connect(device),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        child: isThisConnecting
                            ? const SizedBox(width: 14, height: 14,
                            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                            : const Text('Connect', style: TextStyle(fontSize: 13)),
                      ),
                    ),
                  ]),
                );
              }),
            ] else if (_scanning) ...[
              const SizedBox(height: 20),
              const Center(
                child: Text('Looking for EyeSpark device...',
                    style: TextStyle(color: AppColors.textMuted, fontSize: 13)),
              ),
            ],

            const Spacer(),
            const Text(
              'Power on your ESP32 first. BLE scanning discovers the device automatically — no manual pairing needed.',
              style: TextStyle(color: AppColors.textMuted, fontSize: 12),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}


// ═══════════════════════════════════════════════════════════════
// SETTINGS SCREEN
// ═══════════════════════════════════════════════════════════════

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state    = context.watch<AppState>();
    final settings = state.settings;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          // Voice toggle
          _SettingsCard(
            child: Row(children: [
              const Icon(Icons.record_voice_over_rounded, color: AppColors.primary, size: 20),
              const SizedBox(width: 14),
              const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Voice Alerts', style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w600)),
                Text('Speak obstacle warnings aloud', style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
              ])),
              Switch(
                value: settings.voiceEnabled,
                onChanged: (v) => context.read<AppState>().updateSettings(settings.copyWith(voiceEnabled: v)),
                activeColor: AppColors.primary,
              ),
            ]),
          ),

          const SizedBox(height: 12),

          // Volume slider
          _SettingsCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Icon(Icons.volume_up_rounded, color: AppColors.primary, size: 20),
                const SizedBox(width: 14),
                const Text('Volume', style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w600)),
                const Spacer(),
                Text('${(settings.volume * 100).round()}%',
                    style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
              ]),
              Slider(
                value: settings.volume,
                onChanged: (v) => context.read<AppState>().updateSettings(settings.copyWith(volume: v)),
                activeColor: AppColors.primary,
                inactiveColor: AppColors.cardBorder,
              ),
            ]),
          ),

          const SizedBox(height: 12),

          // Sensitivity
          _SettingsCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Row(children: [
                Icon(Icons.radar_rounded, color: AppColors.primary, size: 20),
                SizedBox(width: 14),
                Text('Detection Sensitivity', style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w600)),
              ]),
              const SizedBox(height: 12),
              Row(children: Sensitivity.values.map((s) {
                final selected = settings.sensitivity == s;
                return Expanded(child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: GestureDetector(
                    onTap: () => context.read<AppState>().updateSettings(settings.copyWith(sensitivity: s)),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: selected ? AppColors.primary.withOpacity(0.2) : Colors.transparent,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                            color: selected ? AppColors.primary : AppColors.cardBorder),
                      ),
                      child: Text(s.name.toUpperCase(),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            color: selected ? AppColors.primary : AppColors.textMuted,
                            fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1),
                      ),
                    ),
                  ),
                ));
              }).toList()),
            ]),
          ),

          const SizedBox(height: 24),

          // Detection range reference
          _SettingsCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Detection Ranges', style: TextStyle(color: AppColors.textSecondary, fontSize: 12, letterSpacing: 1.2)),
              const SizedBox(height: 14),
              _RangeRow('0 – 30 cm',  'DANGER',  AppColors.danger),
              const SizedBox(height: 8),
              _RangeRow('31 – 80 cm', 'CAUTION', AppColors.caution),
              const SizedBox(height: 8),
              _RangeRow('81+ cm',     'SAFE',    AppColors.safe),
            ]),
          ),
        ],
      ),
    );
  }
}

class _SettingsCard extends StatelessWidget {
  final Widget child;
  const _SettingsCard({required this.child});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: AppColors.card,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: AppColors.cardBorder),
    ),
    child: child,
  );
}

class _RangeRow extends StatelessWidget {
  final String range, label;
  final Color color;
  const _RangeRow(this.range, this.label, this.color);

  @override
  Widget build(BuildContext context) => Row(children: [
    Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
    const SizedBox(width: 10),
    Text(range, style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
    const Spacer(),
    Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.15),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(label, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1)),
    ),
  ]);
}