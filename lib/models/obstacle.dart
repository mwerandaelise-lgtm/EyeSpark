// lib/models/obstacle.dart
// ─────────────────────────────────────────────────────────────
// Type definitions mirroring the original documentation's
// TypeScript types, converted to Dart.

enum Direction { left, center, right }

enum Severity { high, medium, low, unknown }

enum Sensitivity { low, medium, high }

// ── Severity classification (matches documentation §4.4) ─────
Severity getSeverity(int distance) {
  if (distance <= 0)  return Severity.unknown;
  if (distance <= 30) return Severity.high;
  if (distance <= 80) return Severity.medium;
  return Severity.low;
}

String severityLabel(Severity s) {
  switch (s) {
    case Severity.high:    return 'DANGER';
    case Severity.medium:  return 'CAUTION';
    case Severity.low:     return 'SAFE';
    case Severity.unknown: return 'UNKNOWN';
  }
}

// ── Real-time obstacle data ───────────────────────────────────
class ObstacleData {
  final int distance;
  final Direction direction;
  final DateTime timestamp;
  final Severity severity;

  ObstacleData({
    required this.distance,
    required this.direction,
    required this.timestamp,
    required this.severity,
  });

  factory ObstacleData.fromJson(Map<String, dynamic> json) {
    final distance = (json['distance'] as num).toInt();
    return ObstacleData(
      distance:  distance,
      direction: _parseDirection(json['direction'] as String? ?? 'center'),
      timestamp: DateTime.now(),
      severity:  getSeverity(distance),
    );
  }

  static Direction _parseDirection(String d) {
    switch (d) {
      case 'left':  return Direction.left;
      case 'right': return Direction.right;
      default:      return Direction.center;
    }
  }
}

// ── Logged detection record ───────────────────────────────────
class DetectionRecord {
  final String id;
  final int distance;
  final Direction direction;
  final Severity severity;
  final DateTime timestamp;

  DetectionRecord({
    required this.id,
    required this.distance,
    required this.direction,
    required this.severity,
    required this.timestamp,
  });

  Map<String, dynamic> toJson() => {
    'id':        id,
    'distance':  distance,
    'direction': direction.name,
    'severity':  severity.name,
    'timestamp': timestamp.toIso8601String(),
  };

  factory DetectionRecord.fromJson(Map<String, dynamic> json) {
    return DetectionRecord(
      id:        json['id'] as String,
      distance:  (json['distance'] as num).toInt(),
      direction: Direction.values.firstWhere((d) => d.name == json['direction'], orElse: () => Direction.center),
      severity:  Severity.values.firstWhere((s) => s.name == json['severity'],  orElse: () => Severity.unknown),
      timestamp: DateTime.parse(json['timestamp'] as String),
    );
  }
}

// ── App settings ──────────────────────────────────────────────
class AppSettings {
  final bool voiceEnabled;
  final double volume;        // 0.0 – 1.0
  final double speechRate;    // 0.1 – 1.0 (slow to fast)
  final Sensitivity sensitivity;

  const AppSettings({
    this.voiceEnabled = true,
    this.volume = 0.8,
    this.speechRate = 0.45,
    this.sensitivity = Sensitivity.medium,
  });

  AppSettings copyWith({
    bool? voiceEnabled,
    double? volume,
    double? speechRate,
    Sensitivity? sensitivity,
  }) => AppSettings(
    voiceEnabled: voiceEnabled ?? this.voiceEnabled,
    volume:       volume       ?? this.volume,
    speechRate:   speechRate   ?? this.speechRate,
    sensitivity:  sensitivity  ?? this.sensitivity,
  );
}