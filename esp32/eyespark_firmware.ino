/*
 * EyeSpark — ESP32 BLE Firmware
 * ─────────────────────────────────────────────────────────────
 * Single HC-SR04 ultrasonic sensor + Bluetooth Low Energy (BLE)
 * Sends JSON obstacle data to Flutter Android app via BLE notify
 *
 * Wiring:
 *   HC-SR04  VCC  → ESP32 3.3V (or 5V)
 *   HC-SR04  GND  → ESP32 GND
 *   HC-SR04  TRIG → ESP32 GPIO 5
 *   HC-SR04  ECHO → ESP32 GPIO 18
 *
 * Arduino IDE setup:
 *   Board   : "ESP32 Dev Module"
 *   Library : Install "ArduinoJson" via Library Manager
 *   Upload  : Select correct COM port → Upload
 *
 * BLE UUIDs (must match Flutter app exactly):
 *   Service      : 12345678-1234-1234-1234-123456789ABC
 *   Characteristic: 87654321-4321-4321-4321-CBA987654321
 */

#include <BLEDevice.h>
#include <BLEServer.h>
#include <BLEUtils.h>
#include <BLE2902.h>
#include <ArduinoJson.h>

// ── Pins ──────────────────────────────────────────────────────
#define TRIG_PIN 5
#define ECHO_PIN 18

// ── BLE identifiers ───────────────────────────────────────────
#define DEVICE_NAME         "EyeSpark"
#define SERVICE_UUID        "12345678-1234-1234-1234-123456789ABC"
#define CHARACTERISTIC_UUID "87654321-4321-4321-4321-CBA987654321"

// ── Severity thresholds (cm) ──────────────────────────────────
const int HIGH_THRESHOLD   = 30;   // 0–30cm   → DANGER
const int MEDIUM_THRESHOLD = 80;   // 31–80cm  → CAUTION
// 81cm+                           → SAFE

// ── Timing ────────────────────────────────────────────────────
const unsigned long SEND_INTERVAL = 300;  // ms between readings
unsigned long lastSend = 0;

// ── BLE globals ───────────────────────────────────────────────
BLEServer*         pServer         = nullptr;
BLECharacteristic* pCharacteristic = nullptr;
bool               deviceConnected = false;
bool               oldConnected    = false;

// ── BLE connection callbacks ──────────────────────────────────
class ServerCallbacks : public BLEServerCallbacks {
    void onConnect(BLEServer* pServer) override {
      deviceConnected = true;
      Serial.println("Client connected");
    }
    void onDisconnect(BLEServer* pServer) override {
      deviceConnected = false;
      Serial.println("Client disconnected");
    }
};

// ─────────────────────────────────────────────────────────────
void setup() {
  Serial.begin(115200);
  pinMode(TRIG_PIN, OUTPUT);
  pinMode(ECHO_PIN, INPUT);

  // Init BLE
  BLEDevice::init(DEVICE_NAME);
  pServer = BLEDevice::createServer();
  pServer->setCallbacks(new ServerCallbacks());

  // Create service + characteristic
  BLEService* pService = pServer->createService(SERVICE_UUID);
  pCharacteristic = pService->createCharacteristic(
          CHARACTERISTIC_UUID,
          BLECharacteristic::PROPERTY_READ |
          BLECharacteristic::PROPERTY_NOTIFY
  );

  // Add Client Characteristic Configuration Descriptor (required for notify)
  pCharacteristic->addDescriptor(new BLE2902());

  pService->start();

  // Start advertising so the phone can find the device
  BLEAdvertising* pAdvertising = BLEDevice::getAdvertising();
  pAdvertising->addServiceUUID(SERVICE_UUID);
  pAdvertising->setScanResponse(true);
  pAdvertising->setMinPreferred(0x06);  // Helps with iPhone connections
  pAdvertising->setMinPreferred(0x12);
  BLEDevice::startAdvertising();

  Serial.println("EyeSpark BLE advertising. Waiting for app to connect...");
}

// ── Read distance in cm ───────────────────────────────────────
long readDistanceCM() {
  digitalWrite(TRIG_PIN, LOW);
  delayMicroseconds(2);
  digitalWrite(TRIG_PIN, HIGH);
  delayMicroseconds(10);
  digitalWrite(TRIG_PIN, LOW);

  long duration = pulseIn(ECHO_PIN, HIGH, 30000);
  long distance = duration * 0.034 / 2;

  if (distance <= 0 || distance > 400) return 0;
  return distance;
}

// ── Classify severity ─────────────────────────────────────────
String getSeverity(long distance) {
  if (distance == 0)                  return "unknown";
  if (distance <= HIGH_THRESHOLD)     return "high";
  if (distance <= MEDIUM_THRESHOLD)   return "medium";
  return "low";
}

// ── Build JSON and notify connected client ─────────────────────
void sendObstacleData(long distance) {
  StaticJsonDocument<128> doc;
  doc["type"]      = "obstacle";
  doc["distance"]  = distance;
  doc["direction"] = "center";
  doc["severity"]  = getSeverity(distance);
  doc["timestamp"] = millis();

  String json;
  serializeJson(doc, json);

  // Send via BLE notify
  pCharacteristic->setValue(json.c_str());
  pCharacteristic->notify();

  Serial.println("BLE TX: " + json);
}

// ─────────────────────────────────────────────────────────────
void loop() {
  // Handle reconnection — restart advertising after disconnect
  if (!deviceConnected && oldConnected) {
    delay(500);
    pServer->startAdvertising();
    Serial.println("Restarting BLE advertising...");
    oldConnected = false;
  }
  if (deviceConnected && !oldConnected) {
    oldConnected = true;
  }

  // Read and send distance only when a client is connected
  if (deviceConnected) {
    unsigned long now = millis();
    if (now - lastSend >= SEND_INTERVAL) {
      lastSend = now;
      long dist = readDistanceCM();
      if (dist > 0) sendObstacleData(dist);
    }
  }
}
