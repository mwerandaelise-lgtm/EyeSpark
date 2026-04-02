# EyeSpark — Setup Guide
## How to Open, Run & Build Your App in Android Studio

---

## STEP 1 — Install the required tools

You need these installed on your PC:

### 1A. Flutter SDK
1. Go to: https://docs.flutter.dev/get-started/install/windows
2. Download the Flutter zip
3. Extract it to `C:\flutter` (don't put it in Program Files)
4. Add `C:\flutter\bin` to your system PATH:
   - Search "environment variables" in Windows
   - Edit "Path" → Add `C:\flutter\bin`
5. Open a terminal and run: `flutter doctor`

### 1B. Android Studio
1. Go to: https://developer.android.com/studio
2. Download and install Android Studio
3. During setup, install:
   - Android SDK
   - Android SDK Platform-Tools
   - Android Virtual Device (AVD)

### 1C. Flutter Plugin in Android Studio
1. Open Android Studio
2. Go to: File → Settings → Plugins
3. Search "Flutter" → Install
4. It will also ask to install "Dart" → Install both
5. Restart Android Studio

---

## STEP 2 — Open the EyeSpark project

1. Open Android Studio
2. Click **"Open"** (not "New Project")
3. Navigate to the `eyespark_flutter` folder you downloaded
4. Click **OK**
5. Android Studio will detect it as a Flutter project automatically

---

## STEP 3 — Get dependencies

Once the project opens:

1. Android Studio will show a banner: **"pub get"** — click it
   OR open the Terminal at the bottom and type:
   ```
   flutter pub get
   ```
2. Wait for it to finish downloading all packages

---

## STEP 4 — Add your Claude API key

1. In Android Studio, open:
   `lib/services/claude_service.dart`
2. Find this line:
   ```dart
   static const _apiKey = 'YOUR_CLAUDE_API_KEY_HERE';
   ```
3. Replace `YOUR_CLAUDE_API_KEY_HERE` with your real key
4. Get your free key at: https://console.anthropic.com

---

## STEP 5 — Connect your Android phone

1. On your Android phone:
   - Go to **Settings → About Phone**
   - Tap **Build Number** 7 times to enable Developer Mode
   - Go to **Settings → Developer Options**
   - Enable **USB Debugging**
2. Plug your phone into your PC with a USB cable
3. Accept the "Allow USB Debugging" prompt on your phone
4. In Android Studio, your phone will appear in the device dropdown at the top

---

## STEP 6 — Run the app

1. Select your phone from the device dropdown at the top of Android Studio
2. Click the **▶ Run** button (green play button)
3. The app will build and install on your phone automatically
4. First build takes 2–5 minutes — subsequent builds are much faster

---

## STEP 7 — Build a downloadable APK

When you're ready to share or distribute the app:

1. In Android Studio, go to:
   **Build → Build Bundle(s) / APK(s) → Build APK(s)**
2. Wait for the build to finish
3. Click **"locate"** in the success notification
4. Your APK will be at:
   `eyespark_flutter/build/app/outputs/flutter-apk/app-debug.apk`
5. Send this APK file to any Android phone and install it!

   ⚠️ To install the APK on another phone, enable:
   Settings → Install Unknown Apps → Allow

---

## STEP 8 — ESP32 Setup (Hardware)

1. Download Arduino IDE: https://www.arduino.cc/en/software
2. Open Arduino IDE → File → Preferences
3. Paste this in "Additional Board URLs":
   ```
   https://raw.githubusercontent.com/espressif/arduino-esp32/gh-pages/package_esp32_index.json
   ```
4. Tools → Board Manager → search "esp32" → Install
5. Tools → Manage Libraries → search "ArduinoJson" → Install
6. Open `esp32/eyespark_firmware.ino`
7. Tools → Board → "ESP32 Dev Module"
8. Select your COM port → click **Upload**

**Wiring (HC-SR04 to ESP32):**
```
HC-SR04 VCC  → ESP32 3.3V
HC-SR04 GND  → ESP32 GND
HC-SR04 TRIG → ESP32 GPIO 5
HC-SR04 ECHO → ESP32 GPIO 18
```

---

## Troubleshooting

| Problem | Fix |
|---------|-----|
| `flutter: command not found` | Add `C:\flutter\bin` to PATH and restart terminal |
| `No devices found` | Enable USB debugging on phone, try different USB cable |
| BLE not scanning | Enable Location permission in phone Settings → Apps → EyeSpark |
| Camera black screen | Grant Camera permission in phone Settings → Apps → EyeSpark |
| Build fails with SDK error | Open SDK Manager in Android Studio, install API 34 |
| `pub get` fails | Check internet connection, run `flutter clean` then `flutter pub get` |

---

## Project File Structure

```
eyespark_flutter/               ← Open THIS folder in Android Studio
├── lib/
│   ├── main.dart               ← App entry point
│   ├── models/obstacle.dart    ← Data types
│   ├── providers/app_state.dart← State management
│   ├── services/
│   │   ├── bluetooth_service.dart  ← BLE connection
│   │   ├── tts_service.dart        ← Voice alerts
│   │   └── claude_service.dart     ← AI scene description
│   ├── screens/
│   │   ├── home_screen.dart        ← Dashboard
│   │   ├── camera_screen.dart      ← Live camera
│   │   └── other_screens.dart      ← History, Connection, Settings
│   ├── widgets/severity_ring.dart  ← Distance ring widget
│   └── theme/app_theme.dart        ← Dark theme
├── android/                    ← Android-specific config (don't edit)
├── esp32/
│   └── eyespark_firmware.ino   ← Upload this to your ESP32
└── pubspec.yaml                ← Dependencies list
```
