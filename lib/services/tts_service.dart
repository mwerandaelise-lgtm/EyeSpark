// lib/services/tts_service.dart

import 'package:flutter_tts/flutter_tts.dart';
import '../models/obstacle.dart';

class TtsService {
  final FlutterTts _tts = FlutterTts();
  DateTime? _lastSpokenAt;
  String _lastMessage = '';

  static const _cooldowns = {
    Severity.high:    Duration(seconds: 1),
    Severity.medium:  Duration(seconds: 3),
    Severity.low:     Duration(seconds: 5),
    Severity.unknown: Duration(seconds: 3),
  };

  Future<void> init() async {
    await _tts.setLanguage('en-US');
    await _tts.awaitSpeakCompletion(false);
  }

  Future<void> speak(String text,
      {double rate = 0.9, double pitch = 1.1, double volume = 0.9}) async {
    if (text.isEmpty) return;
    await _tts.stop();
    await _tts.setSpeechRate(rate);
    await _tts.setPitch(pitch);
    await _tts.setVolume(volume);
    await _tts.speak(text);
    _lastMessage = text;
  }

  Future<void> speakIfNew(String text, {double volume = 0.9}) async {
    if (text.isEmpty || text == _lastMessage) return;
    await speak(text, volume: volume);
  }

  // ── Distance announcement — always includes exact cm ─────────
  Future<void> announceObstacle(ObstacleData obs,
      {bool voiceEnabled = true, double volume = 0.9}) async {
    if (!voiceEnabled) return;

    final now = DateTime.now();
    final cooldown = _cooldowns[obs.severity] ?? const Duration(seconds: 2);
    if (_lastSpokenAt != null &&
        now.difference(_lastSpokenAt!) < cooldown) return;
    _lastSpokenAt = now;

    final message = _buildMessage(obs);
    final (rate, pitch) = _voiceParams(obs.severity);
    await speak(message, rate: rate, pitch: pitch, volume: volume);
  }

  // ── Always speaks the exact distance number ───────────────────
  String _buildMessage(ObstacleData obs) {
    switch (obs.severity) {
      case Severity.high:
      // e.g. "Danger! 8 centimeters"
        return 'Danger! ${obs.distance} centimeters';
      case Severity.medium:
      // e.g. "Caution, 42 centimeters"
        return 'Caution, ${obs.distance} centimeters';
      case Severity.low:
        return 'Clear';
      case Severity.unknown:
        return 'Obstacle detected';
    }
  }

  (double rate, double pitch) _voiceParams(Severity s) {
    switch (s) {
      case Severity.high:   return (1.05, 1.20);
      case Severity.medium: return (0.90, 1.10);
      case Severity.low:    return (0.85, 1.05);
      default:              return (0.90, 1.10);
    }
  }

  Future<void> stop() async => _tts.stop();
}