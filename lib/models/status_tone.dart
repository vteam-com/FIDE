import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/core_constants.dart';

/// The meaning of a status shown to the user, giving every badge, toast
/// and indicator of that meaning the same wording; `StatusToneStyle` gives
/// it the same icon and color.
enum StatusTone {
  /// Something finished or is available.
  success(
    messageLabel: AppStrings.successMessage,
    messageDuration: AppDuration.messageSuccess,
  ),

  /// Something needs attention but still works.
  warning(
    messageLabel: AppStrings.warningMessage,
    messageDuration: AppDuration.messageWarning,
  ),

  /// Something failed or is missing; its messages can be copied, as they
  /// are the ones users paste into reports.
  error(
    messageLabel: AppStrings.errorMessage,
    messageDuration: AppDuration.messageError,
    messageCopyable: true,
  ),

  /// Neutral information.
  info(
    messageLabel: AppStrings.informationMessage,
    messageDuration: AppDuration.messageInfo,
  ),

  /// No particular meaning.
  neutral(
    messageLabel: AppStrings.informationMessage,
    messageDuration: AppDuration.messageInfo,
  );

  const StatusTone({
    required this.messageLabel,
    required this.messageDuration,
    this.messageCopyable = false,
  });

  /// Whether a message of this tone offers to copy its text.
  final bool messageCopyable;

  /// The tone of a [score] out of [AppMetric.maxScore]: error below
  /// [AppMetric.criticalScoreThreshold], warning below
  /// [AppMetric.warningScoreThreshold], success otherwise, as every score
  /// badge and gauge reads it.
  static StatusTone ofScore(int score) =>
      score < AppMetric.criticalScoreThreshold
      ? error
      : score < AppMetric.warningScoreThreshold
      ? warning
      : success;

  /// The most serious of [tones], an error before a warning; null when
  /// they hold neither, as information asks nothing.
  static StatusTone? mostSerious(Iterable<StatusTone> tones) {
    final asked = tones.toSet();
    return asked.contains(error)
        ? error
        : asked.contains(warning)
        ? warning
        : null;
  }

  /// Whether a status of this tone asks the user to act: a warning or an
  /// error, not information.
  bool get needsAttention => this == warning || this == error;

  /// How long a message of this tone stays on screen.
  final Duration messageDuration;

  /// What a message of this tone is, for its tooltip and screen readers.
  final String messageLabel;
}
