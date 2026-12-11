import 'package:fide/constants/constants.dart';
import 'package:fide/models/architecture_layout.dart';
import 'package:fide/providers/persisted_notifier.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// How the Architecture view arranges the files, persisted; see
/// [ArchitectureOrientationNotifier].
final architectureOrientationProvider =
    NotifierProvider<ArchitectureOrientationNotifier, ArchitectureOrientation>(
      ArchitectureOrientationNotifier.new,
    );

/// The Architecture view's arrangement, file layers top down or left to
/// right, or folder layers, persisted to preferences.
class ArchitectureOrientationNotifier
    extends PersistedEnumNotifier<ArchitectureOrientation> {
  /// Starts top down, as layers of a cake; call [load] to restore the
  /// saved choice.
  ArchitectureOrientationNotifier()
    : super(
        ArchitectureOrientation.topDown,
        PrefKeys.architectureOrientation,
        ArchitectureOrientation.values,
      );
}
