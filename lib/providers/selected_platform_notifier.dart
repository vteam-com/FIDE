import 'package:fide/constants/constants.dart';
import 'package:fide/models/flutter_platform.dart';
import 'package:fide/providers/persisted_notifier.dart';
import 'package:fide/providers/platform_service_providers.dart';
import 'package:fide/providers/project_lifecycle_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The Execute panel's build target.
final selectedPlatformProvider =
    NotifierProvider<SelectedPlatformNotifier, FlutterPlatform>(
      SelectedPlatformNotifier.new,
    );

/// The build target chosen in the Execute panel, persisted to preferences.
///
/// A project opening on a platform it can't run, as the project lacks its
/// folder or this computer can't build it, shows instead the one [runnableOf]
/// picks, so the title bar's Play never starts out blocked on a choice the
/// user didn't make; that pick isn't saved, so the platform the user chose
/// stays theirs for the next project having it.
class SelectedPlatformNotifier extends PersistedEnumNotifier<FlutterPlatform> {
  /// Target used until a saved choice is restored.
  static const FlutterPlatform defaultPlatform = FlutterPlatform.android;

  /// Starts at [defaultPlatform]; call [load] to restore the saved choice.
  SelectedPlatformNotifier()
    : super(defaultPlatform, PrefKeys.selectedPlatform, FlutterPlatform.values);

  @override
  FlutterPlatform build() {
    ref.listen(openProjectPath, (previous, next) {
      if (next != null && next != previous) _fitTo(next);
    });
    return super.build();
  }

  /// The platform of [configured], the platforms a project has, that the
  /// computer runs first: its own desktop ([host]), then web, then the
  /// others in their order; null when it can build none of them.
  static FlutterPlatform? runnableOf(
    Set<FlutterPlatform> configured,
    FlutterPlatform? host,
  ) {
    final preferred = [?host, FlutterPlatform.web, ...FlutterPlatform.values];
    for (final platform in preferred) {
      if (configured.contains(platform) && platform.canBuildOn(host)) {
        return platform;
      }
    }
    return null;
  }

  /// Shows the platform [runnableOf] picks for the project at
  /// [projectPath] when it can't run on the one shown, without saving it.
  void _fitTo(String projectPath) {
    final configured = ref
        .read(projectConfigReaderProvider)
        .platforms(projectPath);
    final host = ref.read(hostPlatformProvider);
    if (configured.contains(state) && state.canBuildOn(host)) return;
    state = runnableOf(configured, host) ?? state;
  }
}
