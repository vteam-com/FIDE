import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/build_artifacts.dart';
import 'package:fide/models/flutter_platform.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/widget_services/file_action.dart';
import 'package:fide/widgets/compact_text_button.dart';
import 'package:fide/widgets/detail_row.dart';
import 'package:fide/widgets/status_indicator.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

/// The Run & Debug tab's [selectedPlatform], under its picker: its
/// [actions], then why it can't build when it can't, as a warning, then
/// its last build: when, its size and its folder, with Reveal in Finder.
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
    // Whether it builds shows once: the warning under the actions, which
    // show disabled when it can't
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.medium,
      children: [widget.actions, ?_buildBlocker(), _buildOutput()],
    );
  }

  /// The platform's last build: when, its size and its folder, which
  /// Reveal in Finder shows, once something is built.
  Widget _buildOutput() {
    final location = _artifacts.location;
    final shell = ref.read(desktopShellProvider);
    const reveal = FileAction.revealInFileManager;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DetailRow('Last Build', _artifacts.lastBuildTime),
        DetailRow(AppStrings.size, _artifacts.size),
        if (location != null) ...[
          DetailRow('Location', p.relative(location, from: widget.projectPath)),
          CompactTextButton(
            icon: reveal.icon,
            label: reveal.labelIn(shell),
            onPressed: () =>
                reveal.run(context, ref, location, isDirectory: true),
          ),
        ],
      ],
    );
  }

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
