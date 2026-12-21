import 'dart:io';

import 'package:fide/services/process_runner.dart';
import 'package:logging/logging.dart';

/// How much memory the computer has, which decides the local model FIDE
/// answers with until the user picks one (`LocalModel.forMemory`).
abstract final class SystemMemory {
  static final Logger _logger = Logger('SystemMemory');

  /// Bytes in a GB, as macOS's `hw.memsize` counts them.
  static const int _bytesPerGb = 1 << 30;

  /// KB in a GB, as Linux's `/proc/meminfo` counts them.
  static const int _kbPerGb = 1 << 20;

  /// The command printing macOS's memory in bytes.
  static const String _sysctl = 'sysctl';

  /// `/proc/meminfo`'s line of the memory Linux can use, in KB.
  static final RegExp _memTotal = RegExp(
    r'^MemTotal:\s+(\d+)\s*kB',
    multiLine: true,
  );

  /// Linux's memory report.
  static const String _meminfo = '/proc/meminfo';

  /// The computer's memory in whole GB, rounded down: macOS's
  /// `hw.memsize`, Linux's `MemTotal`, which leaves out what the kernel
  /// keeps, so a 32 GB computer reads a little under 32 (rounded up
  /// there); null on another system or when it can't be read. Read
  /// without blocking, as `sysctl` is a process to start, through
  /// [runner].
  static Future<int?> gigabytes([
    ProcessRunner runner = const ProcessRunner(),
  ]) async {
    if (Platform.isMacOS) {
      final output = await runner.outputOf(_sysctl, ['-n', 'hw.memsize']);
      final bytes = int.tryParse(output?.trim() ?? '');
      return bytes == null ? null : bytes ~/ _bytesPerGb;
    }
    if (Platform.isLinux) {
      try {
        final match = _memTotal.firstMatch(await File(_meminfo).readAsString());
        final kb = int.tryParse(match?.group(1) ?? '');
        return kb == null ? null : (kb / _kbPerGb).ceil();
      } on FileSystemException catch (e) {
        _logger.info('Memory not read: $e');
      }
    }
    return null;
  }
}
