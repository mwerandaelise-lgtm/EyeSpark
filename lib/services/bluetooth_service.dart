// lib/services/bluetooth_service.dart
// ─────────────────────────────────────────────────────────────
// BLE connection to ESP32 "EyeSpark" device
// Uses flutter_reactive_ble for reliable BLE on Android
// Subscribes to the obstacle notify characteristic and
// forwards parsed JSON to AppState

import 'dart:async';
import 'dart:convert';
import 'package:flutter_reactive_ble/flutter_reactive_ble.dart';
import '../providers/app_state.dart';

class EyeSparkBluetooth {
  // ── BLE UUIDs — must match firmware exactly ──────────────────
  static const _deviceName      = 'EyeSpark';
  static final _serviceUuid     = Uuid.parse('12345678-1234-1234-1234-123456789ABC');
  static final _characteristicUuid = Uuid.parse('87654321-4321-4321-4321-CBA987654321');

  final _ble = FlutterReactiveBle();
  final AppState appState;

  StreamSubscription<DiscoveredDevice>? _scanSub;
  StreamSubscription<ConnectionStateUpdate>? _connSub;
  StreamSubscription<List<int>>? _notifySub;

  String? _connectedDeviceId;

  EyeSparkBluetooth(this.appState);

  // ── Scan for BLE devices ──────────────────────────────────────
  // Returns a stream of discovered devices filtered by service UUID
  Stream<DiscoveredDevice> scanDevices() {
    return _ble.scanForDevices(
      withServices: [_serviceUuid],
      scanMode: ScanMode.lowLatency,
    );
  }

  // ── Connect to a specific device ─────────────────────────────
  Future<bool> connectTo(DiscoveredDevice device) async {
    final completer = Completer<bool>();

    _connSub = _ble
        .connectToDevice(
      id: device.id,
      servicesWithCharacteristicsToDiscover: {
        _serviceUuid: [_characteristicUuid],
      },
      connectionTimeout: const Duration(seconds: 10),
    )
        .listen(
          (update) async {
        switch (update.connectionState) {
          case DeviceConnectionState.connected:
            _connectedDeviceId = device.id;
            appState.connectDevice(device.name.isEmpty ? _deviceName : device.name);
            // Request larger MTU to receive packets longer than 20 bytes
            await _ble.requestMtu(deviceId: device.id, mtu: 512);
            _subscribeToNotifications(device.id);
            if (!completer.isCompleted) completer.complete(true);
            break;

          case DeviceConnectionState.disconnected:
            appState.disconnectDevice();
            _notifySub?.cancel();
            _connectedDeviceId = null;
            break;

          default:
            break;
        }
      },
      onError: (e) {
        if (!completer.isCompleted) completer.complete(false);
        appState.disconnectDevice();
      },
    );

    return completer.future;
  }

  // ── Subscribe to BLE notify characteristic ────────────────────
  void _subscribeToNotifications(String deviceId) {
    final characteristic = QualifiedCharacteristic(
      serviceId:        _serviceUuid,
      characteristicId: _characteristicUuid,
      deviceId:         deviceId,
    );

    print('[EyeSpark] Subscribing to notifications for $deviceId');

    _notifySub = _ble.subscribeToCharacteristic(characteristic).listen(
          (bytes) {
        final line = utf8.decode(bytes).trim();
        print('[EyeSpark] RAW bytes received: $bytes');
        print('[EyeSpark] Decoded string: "$line"');
        _processLine(line);
      },
      onError: (e) {
        print('[EyeSpark] Notify error: $e');
        appState.disconnectDevice();
      },
    );
  }

  // ── Parse JSON obstacle packet ────────────────────────────────
  void _processLine(String line) {
    if (line.isEmpty) return;
    try {
      final json = jsonDecode(line) as Map<String, dynamic>;
      print('[EyeSpark] Parsed JSON: $json');
      if (json['type'] == 'obstacle') {
        print('[EyeSpark] Calling receiveObstacleFromJson distance=${json['distance']}');
        appState.receiveObstacleFromJson(json);
      } else {
        print('[EyeSpark] Ignored packet type: ${json['type']}');
      }
    } catch (e) {
      print('[EyeSpark] JSON parse error: $e  |  raw: "$line"');
    }
  }

  // ── Disconnect ────────────────────────────────────────────────
  Future<void> disconnect() async {
    await _notifySub?.cancel();
    await _connSub?.cancel();
    await _scanSub?.cancel();
    _connectedDeviceId = null;
    appState.disconnectDevice();
  }

  // ── Stop scanning ─────────────────────────────────────────────
  Future<void> stopScan() async {
    await _scanSub?.cancel();
    _scanSub = null;
  }

  bool get isConnected => _connectedDeviceId != null;
}