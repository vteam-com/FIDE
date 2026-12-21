import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/action_outcome.dart';
import 'package:fide/models/readable_error.dart';
import 'package:fide/services/chat_model.dart';

/// Runs a panel action, turning the failures it is expected to meet into
/// the outcome to show: a cancel into information, any other exception
/// or refusal into `Failed to <action>: …`.
class ActionGuard {
  const ActionGuard._();

  /// The outcome of a change the user cancelled, before it wrote anything.
  static const String cancelledMessage = AppStrings.cancelledNothingChanged;

  /// The outcome of [task], or, when it was cancelled
  /// ([AiCancelledException]), information saying so ([cancelledMessage]),
  /// and when it threw an [Exception] or refused with a [StateError], the
  /// failure saying it failed to [failure], such as `move the files`.
  /// Programming errors are not caught. [O] is [ActionOutcome], or its
  /// nullable type for a task that may end with nothing to tell.
  static Future<O> run<O extends ActionOutcome?>(
    String failure,
    Future<O> Function() task,
  ) async {
    try {
      return await task();
    } on AiCancelledException {
      return const ActionOutcome.info(cancelledMessage) as O;
    } on Exception catch (error) {
      return _failed<O>(failure, error);
    } on StateError catch (error) {
      return _failed<O>(failure, error);
    }
  }

  /// The failure to [failure] with [error].
  static O _failed<O extends ActionOutcome?>(String failure, Object error) =>
      ActionOutcome.failure(ReadableError.failed(failure, error)) as O;
}
