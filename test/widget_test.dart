// test/widget_test.dart
// Basic smoke test — verifies core logic works correctly

import 'package:flutter_test/flutter_test.dart';
import 'package:eyespark/models/obstacle.dart';

void main() {
  test('getSeverity returns correct levels', () {
    expect(getSeverity(0),   Severity.unknown);
    expect(getSeverity(1),   Severity.high);
    expect(getSeverity(30),  Severity.high);
    expect(getSeverity(31),  Severity.medium);
    expect(getSeverity(80),  Severity.medium);
    expect(getSeverity(81),  Severity.low);
    expect(getSeverity(400), Severity.low);
  });
}