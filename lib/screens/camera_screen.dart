// lib/screens/camera_screen.dart
import 'dart:io';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/app_state.dart';
import '../services/vision_service.dart';
import '../services/tts_service.dart';
import '../theme/app_theme.dart';
import '../models/obstacle.dart';

class CameraScreen extends StatefulWidget {
  const CameraScreen({super.key});
  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen>
    with WidgetsBindingObserver {
  CameraController? _controller;
  bool _isInitializing = true;
  bool _isAnalysing    = false;
  String _result       = '';
  String _lastResult   = '';
  DateTime? _lastAnalysis;

  final _vision = VisionService();
  final _tts    = TtsService();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initCamera();
    _vision.init().then((_) {
      if (mounted) setState(() {});
    });
    _tts.init();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<AppState>().addListener(_onBleData);
    });
  }

  // ── Auto-scan triggered directly by BLE data ─────────────────
  // No timer — fires immediately when distance is close enough
  // and cooldown has passed
  void _onBleData() {
    if (!mounted) return;
    final obs = context.read<AppState>().obstacle;
    if (obs == null) return;

    // Only auto-scan if camera tab is active and model is loaded
    if (!_vision.isLoaded) return;
    if (_isAnalysing) return;

    final now      = DateTime.now();
    final distance = obs.distance;

    // Determine cooldown based on urgency
    Duration cooldown;
    if (distance <= 30) {
      cooldown = const Duration(seconds: 3);  // DANGER — scan every 3s
    } else if (distance <= 80) {
      cooldown = const Duration(seconds: 6);  // CAUTION — scan every 6s
    } else {
      return; // FAR — no auto-scan
    }

    // Check cooldown
    if (_lastAnalysis != null &&
        now.difference(_lastAnalysis!) < cooldown) return;

    // Trigger scan
    _analyse();
  }

  Future<void> _initCamera() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        setState(() => _isInitializing = false);
        return;
      }
      _controller = CameraController(
        cameras.first,
        ResolutionPreset.medium,
        enableAudio: false,
      );
      await _controller!.initialize();
      if (mounted) setState(() => _isInitializing = false);
    } catch (_) {
      if (mounted) setState(() => _isInitializing = false);
    }
  }

  Future<void> _analyse() async {
    final ctrl = _controller;
    if (ctrl == null || !ctrl.value.isInitialized) return;
    if (_isAnalysing) return;
    if (!_vision.isLoaded) {
      setState(() => _result = 'TFLite model not loaded');
      return;
    }

    setState(() {
      _isAnalysing = true;
      _result      = 'Detecting...';
    });
    _lastAnalysis = DateTime.now();

    try {
      final xFile  = await ctrl.takePicture();
      final file   = File(xFile.path);
      final result = await _vision.analyseImage(file);

      if (mounted) setState(() => _result = result);

      final appState = context.read<AppState>();
      final severity = appState.obstacle?.severity ?? Severity.unknown;

      if (result != _lastResult || severity == Severity.high) {
        _lastResult = result;
        if (result != 'Nothing clearly detected' &&
            result != 'Model not ready' &&
            result != 'Could not read image') {
          await _tts.speak(result, volume: appState.settings.volume);
        }
      }
    } catch (_) {
      if (mounted) setState(() => _result = 'Detection failed');
    } finally {
      if (mounted) setState(() => _isAnalysing = false);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    context.read<AppState>().removeListener(_onBleData);
    _controller?.dispose();
    _vision.dispose();
    _tts.stop();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final ctrl = _controller;
    if (ctrl == null || !ctrl.value.isInitialized) return;
    if (state == AppLifecycleState.inactive) ctrl.dispose();
    if (state == AppLifecycleState.resumed)  _initCamera();
  }

  @override
  Widget build(BuildContext context) {
    final appState  = context.watch<AppState>();
    final connected = appState.connected;
    final obs       = appState.obstacle;
    final severity  = obs?.severity ?? Severity.unknown;

    String scanStatus = 'Manual mode — tap Scan Now';
    if (connected && obs != null) {
      if (obs.distance <= 30)      scanStatus = 'Auto scanning — 3s interval';
      else if (obs.distance <= 80) scanStatus = 'Auto scanning — 6s interval';
      else                         scanStatus = 'Move closer to auto-scan';
    }

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        title: const Text('Camera',
            style: TextStyle(color: Colors.white)),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Row(children: [
              Container(
                width: 8, height: 8,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: connected ? AppColors.safe : AppColors.danger,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                connected ? 'BLE connected' : 'No sensor',
                style: const TextStyle(color: Colors.white60, fontSize: 12),
              ),
            ]),
          ),
        ],
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [

          // Camera preview
          if (_isInitializing)
            const Center(child: CircularProgressIndicator(
                color: AppColors.primary))
          else if (_controller == null)
            const Center(child: Text('Camera unavailable',
                style: TextStyle(color: Colors.white54)))
          else
            CameraPreview(_controller!),

          // BLE distance banner
          if (connected && obs != null)
            Positioned(
              top: 0, left: 0, right: 0,
              child: Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 16, vertical: 10),
                color: _bannerBg(severity),
                child: Row(children: [
                  Icon(_sevIcon(severity),
                      color: _sevColor(severity), size: 18),
                  const SizedBox(width: 8),
                  Text(
                    '${obs.distance} cm  •  ${severity.name.toUpperCase()}',
                    style: TextStyle(
                      color: _sevColor(severity),
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  const Spacer(),
                  Text(scanStatus,
                      style: TextStyle(
                        color: _sevColor(severity).withOpacity(0.9),
                        fontSize: 11,
                      )),
                ]),
              ),
            ),

          // TFLite status
          Positioned(
            top: connected && obs != null ? 50 : 10,
            left: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(
                  horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: Colors.black54,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Container(
                  width: 6, height: 6,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _vision.isLoaded
                        ? AppColors.safe : AppColors.danger,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  _vision.isLoaded
                      ? 'TFLite ready — offline detection'
                      : 'Model not loaded',
                  style: const TextStyle(
                      color: Colors.white, fontSize: 11),
                ),
              ]),
            ),
          ),

          // Detecting spinner
          if (_isAnalysing)
            const Positioned(
              top: 110, right: 12,
              child: SizedBox(
                width: 20, height: 20,
                child: CircularProgressIndicator(
                    color: Colors.white, strokeWidth: 2),
              ),
            ),

          // Result panel
          if (_result.isNotEmpty && _result != 'Detecting...')
            Positioned(
              bottom: 90, left: 16, right: 16,
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.8),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                      color: AppColors.primary.withOpacity(0.5)),
                ),
                child: Row(children: [
                  const Icon(Icons.surround_sound_rounded,
                      color: AppColors.primary, size: 22),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(_result,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          height: 1.4,
                        )),
                  ),
                ]),
              ),
            ),

          // Manual scan button
          Positioned(
            bottom: 24, left: 16, right: 16,
            child: SizedBox(
              height: 54,
              child: ElevatedButton.icon(
                onPressed: _isAnalysing ? null : _analyse,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
                icon: _isAnalysing
                    ? const SizedBox(width: 18, height: 18,
                    child: CircularProgressIndicator(
                        color: Colors.white, strokeWidth: 2))
                    : const Icon(Icons.remove_red_eye_rounded),
                label: Text(
                    _isAnalysing ? 'Detecting...' : 'Scan Now',
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w600)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Color _bannerBg(Severity s) {
    switch (s) {
      case Severity.high:   return const Color(0xDD2A0A0E);
      case Severity.medium: return const Color(0xDD2A1A00);
      case Severity.low:    return const Color(0xDD0A2A1A);
      default:              return Colors.black54;
    }
  }

  Color _sevColor(Severity s) {
    switch (s) {
      case Severity.high:   return AppColors.danger;
      case Severity.medium: return AppColors.caution;
      case Severity.low:    return AppColors.safe;
      default:              return Colors.white60;
    }
  }

  IconData _sevIcon(Severity s) {
    switch (s) {
      case Severity.high:   return Icons.warning_rounded;
      case Severity.medium: return Icons.info_rounded;
      case Severity.low:    return Icons.check_circle_rounded;
      default:              return Icons.radar;
    }
  }
}