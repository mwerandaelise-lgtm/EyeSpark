// lib/main.dart
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:camera/camera.dart';
import 'models/obstacle.dart';
import 'providers/app_state.dart';
import 'services/bluetooth_service.dart';
import 'services/vision_service.dart';
import 'services/tts_service.dart';
import 'theme/app_theme.dart';
import 'screens/home_screen.dart';
import 'screens/camera_screen.dart';
import 'screens/other_screens.dart';

final _tts = TtsService();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await _tts.init();

  final appState   = AppState()..init();
  final bleService = EyeSparkBluetooth(appState);

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: appState),
        Provider.value(value: bleService),
      ],
      child: const EyeSparkApp(),
    ),
  );
}

class EyeSparkApp extends StatelessWidget {
  const EyeSparkApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'EyeSpark',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: const _RootShell(),
    );
  }
}

class _RootShell extends StatefulWidget {
  const _RootShell();
  @override
  State<_RootShell> createState() => _RootShellState();
}

class _RootShellState extends State<_RootShell> {
  int _tab = 0;

  // ── Camera + Vision live here at root level ──────────────────
  // This way they work on ALL tabs, not just the Camera tab
  CameraController? _camCtrl;
  final _vision = VisionService();
  bool _isAnalysing = false;
  DateTime? _lastAnalysis;
  String _lastSpoken = '';

  static const _screens = [
    HomeScreen(),
    CameraScreen(),
    HistoryScreen(),
    ConnectionScreen(),
    SettingsScreen(),
  ];

  @override
  void initState() {
    super.initState();
    _initCamera();
    _vision.init();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<AppState>().addListener(_onStateChange);
    });
  }

  // ── Init camera at app start ─────────────────────────────────
  Future<void> _initCamera() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) return;
      _camCtrl = CameraController(
        cameras.first,
        ResolutionPreset.medium,
        enableAudio: false,
      );
      await _camCtrl!.initialize();
      if (mounted) setState(() {});
    } catch (e) {
      print('[Camera] Init error: $e');
    }
  }

  ObstacleData? _lastAnnounced;

  // ── Called every time BLE data arrives ──────────────────────
  void _onStateChange() {
    final state = context.read<AppState>();
    final obs   = state.obstacle;
    if (obs == null) return;

    // 1. Announce distance via TTS (always)
    if (obs != _lastAnnounced) {
      _lastAnnounced = obs;
      _tts.announceObstacle(
        obs,
        voiceEnabled: state.settings.voiceEnabled,
        volume:       state.settings.volume,
      );
    }

    // 2. Auto-scan camera when close — works on ANY tab
    if (!_vision.isLoaded) return;
    if (_isAnalysing) return;

    final now      = DateTime.now();
    final distance = obs.distance;

    Duration cooldown;
    if (distance <= 30) {
      cooldown = const Duration(seconds: 3);   // DANGER
    } else if (distance <= 80) {
      cooldown = const Duration(seconds: 6);   // CAUTION
    } else {
      return; // FAR — no auto scan
    }

    if (_lastAnalysis != null &&
        now.difference(_lastAnalysis!) < cooldown) return;

    _autoScan();
  }

  // ── Run TFLite on camera frame ───────────────────────────────
  Future<void> _autoScan() async {
    final ctrl = _camCtrl;
    if (ctrl == null || !ctrl.value.isInitialized) return;
    if (_isAnalysing) return;

    _isAnalysing  = true;
    _lastAnalysis = DateTime.now();

    try {
      final xFile  = await ctrl.takePicture();
      final file   = File(xFile.path);
      final result = await _vision.analyseImage(file);

      print('[AutoScan] Result: $result');

      final state    = context.read<AppState>();
      final severity = state.obstacle?.severity ?? Severity.unknown;

      // Speak result if new or in danger zone
      if ((result != _lastSpoken || severity == Severity.high) &&
          result != 'Nothing clearly detected' &&
          result != 'Model not ready' &&
          result != 'Could not read image' &&
          result != 'Detection error') {
        _lastSpoken = result;
        await _tts.speak(result, volume: state.settings.volume);
      }
    } catch (e) {
      print('[AutoScan] Error: $e');
    } finally {
      _isAnalysing = false;
    }
  }

  @override
  void dispose() {
    context.read<AppState>().removeListener(_onStateChange);
    _camCtrl?.dispose();
    _vision.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final connected = context.watch<AppState>().connected;

    return Scaffold(
      body: IndexedStack(index: _tab, children: _screens),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(
              color: AppColors.cardBorder, width: 1)),
        ),
        child: BottomNavigationBar(
          currentIndex: _tab,
          onTap: (i) => setState(() => _tab = i),
          backgroundColor: AppColors.surface,
          selectedItemColor: AppColors.primary,
          unselectedItemColor: AppColors.textMuted,
          showUnselectedLabels: true,
          type: BottomNavigationBarType.fixed,
          items: [
            const BottomNavigationBarItem(
                icon: Icon(Icons.home_rounded), label: 'Home'),
            const BottomNavigationBarItem(
                icon: Icon(Icons.camera_alt_rounded), label: 'Camera'),
            const BottomNavigationBarItem(
                icon: Icon(Icons.history_rounded), label: 'History'),
            BottomNavigationBarItem(
              icon: Stack(
                clipBehavior: Clip.none,
                children: [
                  const Icon(Icons.bluetooth_rounded),
                  Positioned(
                    right: -2, top: -2,
                    child: Container(
                      width: 8, height: 8,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: connected
                            ? AppColors.safe : AppColors.danger,
                      ),
                    ),
                  ),
                ],
              ),
              label: 'Connect',
            ),
            const BottomNavigationBarItem(
                icon: Icon(Icons.settings_rounded), label: 'Settings'),
          ],
        ),
      ),
    );
  }
}