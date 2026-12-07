/// Formats a [Duration] the way media players show times.
extension ClockTime on Duration {
  /// Digits of the milliseconds after the seconds' point.
  static const int _millisecondDigits = 3;

  /// Digits of the seconds after the minutes.
  static const int _secondDigits = 2;

  /// This duration to the second, as a stopwatch shows it: `0:42`,
  /// `12:05`, `1:02:05` past an hour.
  String get elapsedLabel {
    String twoDigits(int value) => '$value'.padLeft(_secondDigits, '0');
    final seconds = twoDigits(inSeconds.remainder(Duration.secondsPerMinute));
    if (inHours == 0) return '$inMinutes:$seconds';
    final minutes = twoDigits(inMinutes.remainder(Duration.minutesPerHour));
    return '$inHours:$minutes:$seconds';
  }

  /// This duration as minutes, seconds and milliseconds: `0:02.350`,
  /// `12:05.000`.
  String get clockLabel {
    final seconds = inSeconds.remainder(Duration.secondsPerMinute);
    final milliseconds = inMilliseconds.remainder(
      Duration.millisecondsPerSecond,
    );
    return '$inMinutes:${'$seconds'.padLeft(_secondDigits, '0')}'
        '.${'$milliseconds'.padLeft(_millisecondDigits, '0')}';
  }
}
