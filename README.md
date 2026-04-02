# EyeSpark — Smart Obstacle Detection for Blind Users

## What this app does
1. ESP32 + HC-SR04 sensor detects obstacle distance every 500ms
2. Sends distance via BLE to this Flutter app
3. App shows distance on animated severity ring (Red/Amber/Green)
4. Voice announces: "Danger! 20 centimeters" / "Caution, 55 centimeters" / "Clear"
5. When distance < 100cm, camera automatically activates:
   - ML Kit reads text (signs, labels, room numbers)
   - TFLite detects objects (person, chair, door)
   - Speaks result: "Text detected: Exit" / "Chair detected ahead"

## Setup

### 1. Flutter packages
```
flutter pub get
```

### 2. TFLite model (REQUIRED for object detection)
Download mobilenet_v1.tflite from:
https://tfhub.dev/tensorflow/lite-model/mobilenet_v1_1.0_224_quantized/1/metadata/1

Place it at: assets/models/mobilenet_v1.tflite

The labels.txt file is already included in assets/models/

### 3. Flash ESP32 firmware
Open esp32/eyespark_firmware.ino in Arduino IDE
- Board: ESP32 Dev Module
- Upload and verify Serial Monitor shows "EyeSpark BLE advertising..."

### 4. Run the app
```
flutter run
```

## BLE UUIDs (must match firmware)
- Service:        12345678-1234-1234-1234-123456789ABC
- Characteristic: 87654321-4321-4321-4321-CBA987654321

## Severity thresholds
- 0–30cm   → DANGER  (ring red,   voice every 1s)
- 31–80cm  → CAUTION (ring amber, voice every 3s)
- 81cm+    → SAFE    (ring green, voice every 5s)
- <100cm   → camera auto-triggers AI analysis
