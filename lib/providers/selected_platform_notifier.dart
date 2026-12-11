import 'package:fide/constants/constants.dart';
import 'package:fide/models/flutter_platform.dart';
import 'package:fide/providers/persisted_notifier.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The Execute panel's build target.
final selectedPlatformProvider =
    NotifierProvider<SelectedPlatformNotifier, FlutterPlatform>(
      SelectedPlatformNotifier.new,
    );

/// The build target chosen in the Execute panel, persisted to preferences.
class SelectedPlatformNotifier extends PersistedEnumNotifier<FlutterPlatform> {
  /// Target used until a saved choice is restored.
  static const FlutterPlatform defaultPlatform = FlutterPlatform.android;

  /// Starts at [defaultPlatform]; call [load] to restore the saved choice.
  SelectedPlatformNotifier()
    : super(defaultPlatform, PrefKeys.selectedPlatform, FlutterPlatform.values);
}
