import 'package:flutter_test/flutter_test.dart';
import 'package:testkosh/utils/test_attempt_timing.dart';

void main() {
  group('TestAttemptTiming.calculateSeconds', () {
    test('returns maximum of stopwatch, wall clock, and clamped countdown', () {
      final result = TestAttemptTiming.calculateSeconds(
        stopwatchSeconds: 120,
        wallClockSeconds: 185,
        countdownSeconds: 115,
        durationSeconds: 1800,
      );
      expect(result, 185);
    });

    test('clamps negative values to zero', () {
      final result = TestAttemptTiming.calculateSeconds(
        stopwatchSeconds: -10,
        wallClockSeconds: -5,
        countdownSeconds: -20,
        durationSeconds: -100,
      );
      expect(result, 0);
    });

    test('clamps countdown to durationSeconds', () {
      final result = TestAttemptTiming.calculateSeconds(
        stopwatchSeconds: 100,
        wallClockSeconds: 100,
        countdownSeconds: 9999,
        durationSeconds: 600,
      );
      expect(result, 600);
    });
  });
}