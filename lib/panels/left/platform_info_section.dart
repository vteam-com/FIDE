import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/build_artifacts.dart';
import 'package:fide/models/flutter_platform.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/overview_measure_kind.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/providers/app_icon_review_provider.dart';
import 'package:fide/providers/center_view.dart';
import 'package:fide/providers/overview_navigation.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/widget_services/file_actions.dart';
import 'package:fide/widgets/app_icon_image.dart';
import 'package:fide/widgets/compact_icon_button.dart';
import 'package:fide/widgets/container_counter.dart';
import 'package:fide/widgets/detail_row.dart';
import 'package:fide/widgets/detail_section.dart';
import 'package:fide/widgets/platform_icon.dart';
import 'package:fide/widgets/section_panel.dart';
import 'package:fide/widgets/status_indicator.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

/// The Execute panel's section about the [selectedPlatform]: whether the
/// project supports it and this computer can build it, its last build's
/// output and its app icons' problems.
class PlatformInfoSection extends ConsumerStatefulWidget {
  /// Creates the section for [selectedPlatform] of the project at
  /// [projectPath].
  const PlatformInfoSection({
    super.key,
    required this.selectedPlatform,
    required this.isSupported,
    required this.canBuild,
    required this.projectPath,
  });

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
    // How to enable the platform, or why it can't build here, shows once,
    // under this section, where the actions would be
    final (tone, status) = !widget.isSupported
        ? (StatusTone.error, 'Not Enabled')
        : !widget.canBuild
        ? (StatusTone.warning, 'Can\'t Build Here')
        : (StatusTone.success, 'Ready');
    return SectionPanel(
      title: widget.selectedPlatform.displayName,
      rightWidget: StatusIndicator.tone(tone, label: status),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.medium,
        children: [
          DetailSection('Build Info', [
            DetailRow('Last Build', _artifacts.lastBuildTime),
            DetailRow(AppStrings.size, _artifacts.size),
            DetailRow('Location', p.basename(_artifacts.location)),
          ]),
          // The app icon and its file's actions
          Row(
            spacing: AppSpacing.medium,
            children: [
              _buildIcon(),
              Expanded(
                child: switch (_artifacts.appIconPath) {
                  final path? => FileActions(path: path),
                  null => Text(
                    p.basename(_genericIconPath),
                    style: AppTextStyle.captionStrong,
                  ),
                },
              ),
              _buildIconIssues(),
            ],
          ),
        ],
      ),
    );
  }

  /// How many problems the platform's app icons have, then the
  /// overview's Review of them, opening the view fixing them; nothing
  /// when they have none.
  Widget _buildIconIssues() {
    final count =
        ref
            .watch(appIconReviewProvider)
            .value
            ?.issueCountOf(widget.selectedPlatform.name) ??
        0;
    if (count == 0) return const SizedBox();
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpacing.tiny,
      children: [
        ContainerCounter.warning(
          icon: CenterView.appIcons.icon,
          count: count,
          tooltip:
              '${count.count('app icon problem')} on '
              '${widget.selectedPlatform.displayName}',
        ),
        CompactIconButton(
          icon: CenterView.appIcons.icon,
          tooltip: AppStrings.review,
          onPressed: () =>
              reviewOverviewMeasure(ref.read, OverviewMeasureKind.appIcons),
        ),
      ],
    );
  }

  /// Returns the platform icon widget — either an SVG asset or a Material icon fallback.
  Widget _buildIcon() {
    return AppIconImage(
      path: _artifacts.appIconPath,
      size: AppIconSize.large,
      fallback: PlatformIcon(
        platform: widget.selectedPlatform,
        size: AppIconSize.large,
        isSupported: widget.isSupported,
      ),
    );
  }

  /// Bundled icon for the selected platform.
  String get _genericIconPath => widget.selectedPlatform.iconAsset;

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
