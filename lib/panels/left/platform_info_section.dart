import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/action_status.dart';
import 'package:fide/models/build_artifacts.dart';
import 'package:fide/models/flutter_platform.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/providers/command_runner.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/widget_services/file_action.dart';
import 'package:fide/widget_services/run_actions.dart';
import 'package:fide/widgets/detail_row.dart';
import 'package:fide/widgets/icon_menu_item.dart';
import 'package:fide/widgets/more_menu_button.dart';
import 'package:fide/widgets/path_text.dart';
import 'package:fide/widgets/status_indicator.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The Run & Debug tab's [selectedPlatform], under its picker: its
/// [actions], then why it can't build when it can't, as a warning, then
/// its app last built: when, its size, and its path with a path's
/// actions.
class PlatformInfoSection extends ConsumerStatefulWidget {
  /// Creates the section for [selectedPlatform] of the project at
  /// [projectPath].
  const PlatformInfoSection({
    super.key,
    required this.selectedPlatform,
    required this.isSupported,
    required this.canBuild,
    required this.projectPath,
    required this.actions,
  });

  /// The platform's actions (Clean, Build, Run, Debug), atop the section.
  final Widget actions;

  /// Whether this computer can build [selectedPlatform].
  final bool canBuild;

  /// Whether the project has [selectedPlatform]'s folder.
  final bool isSupported;

  /// The open project's folder.
  final String projectPath;

  /// The platform the Execute panel builds and runs.
  final FlutterPlatform selectedPlatform;

  /// Whether a Run & Debug action is starting up: building, or cleaning,
  /// before its app launches or it ends; the app built is read again as
  /// one is done, as it may have built a newer app or removed it.
  static final _startingProvider = commandRunnerProvider.select(
    (runs) =>
        RunActions.ids.any((id) => runs.statusOf(id) == ActionStatus.running),
  );

  @override
  ConsumerState<PlatformInfoSection> createState() =>
      _PlatformInfoSectionState();
}

class _PlatformInfoSectionState extends ConsumerState<PlatformInfoSection> {
  BuildArtifacts _artifacts = BuildArtifacts.pending;

  @override
  void initState() {
    super.initState();
    _inspectArtifacts();
  }

  @override
  void didUpdateWidget(PlatformInfoSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.projectPath != widget.projectPath ||
        oldWidget.selectedPlatform != widget.selectedPlatform) {
      _inspectArtifacts();
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(PlatformInfoSection._startingProvider, (wasStarting, starting) {
      if ((wasStarting ?? false) && !starting) _inspectArtifacts();
    });
    // Whether it builds shows once: the warning under the actions, which
    // show disabled when it can't
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.medium,
      children: [widget.actions, ?_buildBlocker(), _buildOutput()],
    );
  }

  /// The platform's app last built: when, its size, then its path from
  /// the project's folder with the menu of a path's actions, once one is
  /// built.
  Widget _buildOutput() {
    final location = _artifacts.location;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.tiny,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DetailRow('Last build', _artifacts.lastBuildTime),
            DetailRow(AppStrings.size, _artifacts.size),
          ],
        ),
        if (location != null)
          Row(
            spacing: AppSpacing.tiny,
            children: [
              Expanded(
                child: PathText(
                  location,
                  rootPath: widget.projectPath,
                  selectable: true,
                  style: AppTextStyle.caption,
                ),
              ),
              MoreMenuButton(
                onPressed: (position) =>
                    showActionMenu(context, position, _menuOf(location)),
              ),
            ],
          ),
      ],
    );
  }

  /// The menu of the app built at [location]: Reveal in Finder, then its
  /// copies. A built app is neither text to open in FIDE nor shown in its
  /// trees, and it is revealed in its folder, never opened, as opening a
  /// macOS app bundle launches the app.
  List<PopupMenuEntry<VoidCallback>> _menuOf(String location) => [
    for (final action in FileAction.values)
      if (action == FileAction.revealInFileManager || action.isCopy)
        action.menuItem(context, ref, location),
  ];

  /// Why the platform can't build, as a warning: the project lacking its
  /// folder, with how to add it, or the computer unable to build it; null
  /// when it builds.
  Widget? _buildBlocker() {
    final platform = widget.selectedPlatform;
    final String reason;
    if (!widget.isSupported) {
      reason =
          '${AppStrings.debugPlatformMissing(platform.displayName)}.\n\n'
          '${platform.enableInstructions}';
    } else if (!widget.canBuild) {
      reason = platform.cannotBuildOn(ref.watch(hostPlatformProvider));
    } else {
      return null;
    }
    return StatusIndicator.tone(StatusTone.warning, label: reason);
  }

  /// Reads the build output off the UI thread; results for a platform or
  /// project the user has since switched away from are dropped.
  Future<void> _inspectArtifacts() async {
    final platform = widget.selectedPlatform;
    final projectPath = widget.projectPath;
    final artifacts = await ref
        .read(buildArtifactsInspectorProvider)
        .inspect(projectPath, platform);
    if (mounted &&
        platform == widget.selectedPlatform &&
        projectPath == widget.projectPath) {
      setState(() => _artifacts = artifacts);
    }
  }
}
