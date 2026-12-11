// Test submission duration की pure calculation logic.
class TestAttemptTiming {
  const TestAttemptTiming._();

  static int calculateSeconds({
    required int stopwatchSeconds,
    required int wallClockSeconds,
    required int countdownSeconds,
    required int durationSeconds,
  }) {
    final safeDuration = durationSeconds < 0 ? 0 : durationSeconds;
    final safeStopwatch = stopwatchSeconds < 0 ? 0 : stopwatchSeconds;
    final safeWallClock = wallClockSeconds < 0 ? 0 : wallClockSeconds;
    final safeCountdown = countdownSeconds.clamp(0, safeDuration).toInt();

    return [safeStopwatch, safeWallClock, safeCountdown]
        .reduce((a, b) => a > b ? a : b);
  }
}