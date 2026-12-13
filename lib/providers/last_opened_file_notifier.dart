import 'dart:io';

import 'package:fide/constants/constants.dart';
import 'package:fide/models/file_system_item.dart';
import 'package:fide/providers/persisted_notifier.dart';
import 'package:fide/providers/project_lifecycle_providers.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/services/file_type_utils.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logging/logging.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

/// Logs the files that could not be reopened.
final Logger _logger = Logger('LastOpenedFileNotifier');

/// The file last opened in the editor; see [LastOpenedFileNotifier].
final lastOpenedFileProvider =
    NotifierProvider<LastOpenedFileNotifier, String?>(
      LastOpenedFileNotifier.new,
    );

/// The absolute path of the file last opened in the editor, persisted so
/// the project reopens on it next time.
class LastOpenedFileNotifier extends PersistedNotifier<String?> {
  /// Starts with no file; [save] records each file opened and [tryReopen]
  /// restores the saved one, checking it with [fileContentReaderProvider]
  /// and showing it as the [selectedFileProvider].
  @override
  String? initialValue() => null;

  @override
  String? read(SharedPreferences prefs) =>
      prefs.getString(PrefKeys.lastOpenedFile);

  /// Remembers [filePath] so [tryReopen] can restore it next time.
  Future<void> save(String filePath) => persist(filePath);

  /// Opens the saved file again when it is still in the project at
  /// [projectPath], exists, and the editor can show it.
  Future<void> tryReopen(String projectPath) async {
    final reader = ref.read(fileContentReaderProvider);
    try {
      await load();
      final filePath = state;
      if (filePath == null ||
          filePath.isEmpty ||
          !p.isWithin(projectPath, filePath) ||
          !FileTypeUtils.isFileSupportedInEditor(filePath) ||
          !await reader.exists(filePath) ||
          !await reader.isWithinMaxSize(filePath)) {
        return;
      }
      ref
          .read(selectedFileProvider.notifier)
          .set(FileSystemItem.fromPath(filePath));
    } on IOException catch (e) {
      // Reopening is a convenience: the project opens without it
      _logger.info('Last opened file not reopened: $e');
    }
  }

  @override
  Future<void> write(SharedPreferences prefs, String? filePath) =>
      prefs.setString(PrefKeys.lastOpenedFile, filePath ?? '');
}
