import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/app_view_notifier.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/widget_services/app_command.dart';
import 'package:fide/widget_services/recent_project_icon.dart';
import 'package:fide/widgets/centered_scroll_view.dart';
import 'package:fide/widgets/compact_icon_button.dart';
import 'package:fide/widgets/outlined_surface.dart';
import 'package:fide/widgets/page_header.dart';
import 'package:fide/widgets/primary_button.dart';
import 'package:fide/widgets/screen_scaffold.dart';
import 'package:fide/widgets/secondary_button.dart';
import 'package:fide/widgets/section_list.dart';
import 'package:fide/widgets/section_panel.dart';
import 'package:fide/widgets/tree_row.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

/// The welcome screen: open or create a project, or reopen a recent one.
class WelcomeScreen extends ConsumerStatefulWidget {
  /// Creates the welcome screen.
  const WelcomeScreen({super.key});

  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen> {
  @override
  Widget build(BuildContext context) {
    final appVersion = ref.watch(appVersionProvider).value ?? '';
    return ScreenScaffold(
      child: LayoutBuilder(
        builder: (context, _) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            spacing: AppSpacing.xLarge,
            children: [
              // Fixed content at top (centered)
              PageHeader(
                title: ProjectStrings.welcomeTo(AppName.short),
                badge: appVersion.isEmpty ? null : 'v$appVersion',
                subTitle: AppName.full,
              ),
              // Scrollable content taking remaining space
              Expanded(
                child: CenteredScrollView(
                  maxWidth: AppSize.welcomeContentWidth,
                  child: OutlinedSurface(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: AppSpacing.xLarge,
                      children: [
                        // The File menu's commands, as the menus show them
                        PrimaryButton(
                          onPressed: () =>
                              AppCommand.openProject.run(context, ref),
                          icon: AppCommand.openProject.icon,
                          label: AppCommand.openProject.label,
                        ),
                        SecondaryButton(
                          onPressed: () =>
                              AppCommand.createProject.run(context, ref),
                          icon: AppCommand.createProject.icon,
                          label: AppCommand.createProject.label,
                        ),
                        ?_buildRecentProjects(),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  /// The recent projects [mruFoldersProvider] keeps, a row each opening
  /// it, its version and last change after its path, as the title bar's
  /// project menu shows them ([recentProjectFactsProvider]), scrolling
  /// past a few; null when there are none.
  Widget? _buildRecentProjects() {
    final folders = ref.watch(mruFoldersProvider);
    if (folders.isEmpty) return null;
    final accessibleFolders = ref.watch(accessibleMruFoldersProvider);
    return SectionPanel(
      title: ProjectStrings.recentProjects,
      icon: AppIcon.recent,
      isExpanded: true,
      count: folders.length,
      child: SectionList([
        for (final path in folders)
          TreeRow(
            icon: RecentProjectIcon(
              projectPath: path,
              hasAccess: accessibleFolders.contains(path),
            ),
            name: p.basename(path),
            path: path,
            showPath: true,
            // The facts the title bar's project menu shows under its name
            detail: ref
                .watch(recentProjectFactsProvider(path))
                .value
                ?.summary(),
            onTap: accessibleFolders.contains(path)
                ? () => ref.read(appViewProvider.notifier).loadProject(path)
                : null,
            actions: [
              CompactIconButton(
                icon: AppIcon.remove,
                tooltip: ProjectStrings.removeFromRecentProjects,
                onPressed: () =>
                    ref.read(mruFoldersProvider.notifier).remove(path),
              ),
            ],
          ),
      ]),
    );
  }
}
