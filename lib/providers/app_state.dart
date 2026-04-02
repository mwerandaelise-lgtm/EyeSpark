// lib/providers/app_state.dart
// ─────────────────────────────────────────────────────────────
// Centralised state — manages BLE data, history, settings,
// and the camera trigger flag used by the camera screen.
//
// NO CHANGES from original — included for completeness.

import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import '../models/obstacle.dart';

const _uuid = Uuid();
const _maxHistory = 50;

class AppState extends ChangeNotifier {
  // ── Observable state ────────────────────────────────────────
  ObstacleData? obstacle;
  List<DetectionRecord> history = [];
  bool connected  = false;
  String? deviceName;
  AppSettings settings = const AppSettings();

  // ── Camera trigger ──────────────────────────────────────────
  // Set to true when sensor reads < 100cm.
  // CameraScreen watches this and auto-analyses when it fires.
  bool triggerCamera = false;

  // ── Init (load persisted history) ───────────────────────────
  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList('history') ?? [];
    history = raw
        .map((s) => DetectionRecord.fromJson(jsonDecode(s)))
        .toList();
    notifyListeners();
  }

  // ── Receive live data from ESP32 via BLE ─────────────────────
  void receiveObstacleFromJson(Map<String, dynamic> json) {
    final obs = ObstacleData.fromJson(json);
    obstacle = obs;
    _addToHistory(obs.distance, obs.direction, obs.severity);

    // Trigger camera analysis when obstacle is within 100cm
    if (obs.distance > 0 && obs.distance <= 100) {
      triggerCamera = true;
    }

    notifyListeners();
  }

  // ── Camera screen calls this after handling the trigger ──────
  void clearCameraTrigger() {
    triggerCamera = false;
    // No notifyListeners — camera is already handling it
  }

  // ── Simulate detection (test buttons on Home screen) ─────────
  void simulateDetection(int distance, Direction direction) {
    final severity = getSeverity(distance);
    obstacle = ObstacleData(
      distance:  distance,
      direction: direction,
      timestamp: DateTime.now(),
      severity:  severity,
    );
    _addToHistory(distance, direction, severity);
    notifyListeners();
  }

  void clearObstacle() {
    obstacle = null;
    notifyListeners();
  }

  // ── History ──────────────────────────────────────────────────
  void _addToHistory(int distance, Direction direction, Severity severity) {
    final record = DetectionRecord(
      id:        _uuid.v4(),
      distance:  distance,
      direction: direction,
      severity:  severity,
      timestamp: DateTime.now(),
    );
    history = [record, ...history].take(_maxHistory).toList();
    _persistHistory();
  }

  void clearHistory() {
    history = [];
    _persistHistory();
    notifyListeners();
  }

  Future<void> _persistHistory() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      'history',
      history.map((r) => jsonEncode(r.toJson())).toList(),
    );
  }

  // ── Connection ───────────────────────────────────────────────
  void connectDevice(String name) {
    connected = true;
    deviceName = name;
    notifyListeners();
  }

  void disconnectDevice() {
    connected = false;
    deviceName = null;
    obstacle = null;
    notifyListeners();
  }

  // ── Settings ─────────────────────────────────────────────────
  void updateSettings(AppSettings updated) {
    settings = updated;
    notifyListeners();
  }
}
