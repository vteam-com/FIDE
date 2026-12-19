import 'package:logging/logging.dart';
import 'package:vm_service/vm_service.dart' as vm;

/// What [call] to an app's VM service returns, or [fallback] when the VM
/// refuses it, as it does once the isolate resumed or exited meanwhile:
/// logged to [logger], never shown as a failure.
Future<T> vmGuarded<T>(
  Logger logger,
  Future<T> Function() call,
  T fallback,
) async {
  try {
    return await call();
  } on vm.RPCError catch (e) {
    logger.fine('VM service refused: ${e.message}');
  } on vm.SentinelException catch (e) {
    logger.fine('Isolate gone: $e');
  }
  return fallback;
}
