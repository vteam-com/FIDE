import 'package:fide/constants/constants.dart';
import 'package:fide/models/preview_scope.dart';
import 'package:fide/providers/persisted_notifier.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Which previews the Preview panel lists, persisted; see
/// [PreviewScopeNotifier].
final previewScopeProvider =
    NotifierProvider<PreviewScopeNotifier, PreviewScope>(
      PreviewScopeNotifier.new,
    );

/// The Preview panel's Current File or Project choice, persisted to
/// preferences.
class PreviewScopeNotifier extends PersistedEnumNotifier<PreviewScope> {
  /// Starts on the current file; call [load] to restore the saved choice.
  PreviewScopeNotifier()
    : super(PreviewScope.file, PrefKeys.previewScope, PreviewScope.values);
}
