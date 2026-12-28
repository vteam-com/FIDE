import 'dart:async';
import 'dart:io';

import 'package:fide/app_bootstrap.dart';
import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/app_view_state.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/providers/active_terminal.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/app_update_notifier.dart';
import 'package:fide/providers/app_view_notifier.dart';
import 'package:fide/providers/debugger_notifier.dart';
import 'package:fide/providers/local_model_notifier.dart';
import 'package:fide/providers/markdown_preview_notifier.dart';
import 'package:fide/providers/panel_actions.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/providers/settable.dart';
import 'package:fide/providers/test_view_notifier.dart';
import 'package:fide/providers/ui_state_providers.dart';
import 'package:fide/screens/create_project_screen.dart';
import 'package:fide/screens/main_layout.dart';
import 'package:fide/screens/settings_screen.dart';
import 'package:fide/screens/welcome_screen.dart';
import 'package:fide/theme/app_theme.dart';
import 'package:fide/widget_services/app_command.dart';
import 'package:fide/widget_services/app_title_bar.dart';
import 'package:fide/widget_services/native_menu_builder.dart';
import 'package:fide/widgets/menu_shortcuts.dart';
import 'package:fide/widgets/message_box.dart';
import 'package:fide/widgets/user_activity_listener.dart';
import 'package:fide/widgets/zoomed_view.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logging/logging.dart';
import 'package:material_ui/material_ui.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LocaleNumber.useHostLocale(NumberLocale(Platform.localeName));
  final container = ProviderContainer();
  // Read the shell PATH in the background: apps opened from the Dock lack it
  unawaited(container.read(loginShellEnvironmentProvider).load());

  // Setup logging
  Logger.root.level = Level.ALL;

  await initializeWindowManager();

  runApp(UncontrolledProviderScope(container: container, child: const FIDE()));
}

/// Root widget of the FIDE application.
class FIDE extends ConsumerStatefulWidget {
  const FIDE({super.key});

  @override
  ConsumerState<FIDE> createState() => _FIDEState();
}

class _FIDEState extends ConsumerState<FIDE> {
  /// The app navigator's key, whose context shows the messages raised
  /// outside any widget, such as an update announced or a failed project
  /// opening; held by this state, so nothing global reaches the navigator.
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();

  @override
  void initState() {
    super.initState();
    _initializeApp();
  }

  /// Restores the settings and the recent projects, then reopens the most
  /// recent one.
  Future<void> _initializeApp() async {
    await ref.read(themeModeProvider.notifier).load();
    await ref.read(zoomProvider.notifier).load();
    await ref.read(markdownPreviewProvider.notifier).load();
    await ref.read(mruFoldersProvider.notifier).load();
    await ref.read(localModelProvider.notifier).load();
    await ref.read(testViewProvider.notifier).load();
    // The title bar's Play button debugs on it, whichever tab shows
    await ref.read(selectedPlatformProvider.notifier).load();
    if (mounted) await ref.read(appViewProvider.notifier).openRecentProject();
  }

  @override
  Widget build(BuildContext context) {
    _announceUpdates();
    _showErrors(projectOpenErrorProvider, MessageBox.showError);
    _showErrors(
      projectCreationErrorProvider,
      (context, error) => MessageBox.showDetails(
        context,
        title: const Text(ProjectStrings.projectCreationError),
        content: Text(error),
      ),
    );
    final themeMode = ref.watch(themeModeProvider);
    return MaterialApp(
      title: '${AppName.short} - ${AppName.full}',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: themeMode,
      navigatorKey: _navigatorKey,
      // Zooms everything the navigator shows, dialogs included
      builder: (_, child) =>
          ZoomedView(zoom: ref.watch(zoomProvider), child: child!),
      home: Scaffold(
        // Consumer so the gradient resolves against the app theme, not the
        // context above MaterialApp
        // The native menu, or MenuShortcuts where there is none, binds each
        // menu shortcut's main key; this binds the aliases.
        // The autofocused Focus routes keys here before any widget has focus
        body: CallbackShortcuts(
          bindings: {
            AppShortcut.onPlatform(AppShortcut.quickOpenAlias): _quickOpenFile,
            AppShortcut.onPlatform(AppShortcut.zoomInAlias): ref
                .read(zoomProvider.notifier)
                .zoomIn,
          },
          child: Focus(
            autofocus: true,
            // Only the gradient follows the active panel: the menus and the
            // views are the Consumer's child
            child: Consumer(
              builder: (context, ref, child) => AnimatedContainer(
                duration: AppDuration.gradientMove,
                curve: Curves.easeInOut,
                decoration: AppTheme.workspaceBackground(
                  context,
                  center: ref.watch(workspaceGradientCenterProvider),
                ),
                child: child,
              ),
              // The menus follow whether the terminal is active, for Clear
              // Terminal, and the debugger of the platform shown: whether
              // its app runs, for Hot Reload, and its status, for its
              // commands, which creates that debugger, kept, ready for the
              // platform's next debug run; the views are built
              // once, as the Consumer's child
              child: Consumer(
                builder: (context, ref, content) {
                  ref.watch(terminalActiveProvider);
                  ref.watch(
                    shownDebuggerProvider.select(
                      (debug) => (debug.status, debug.runId != null),
                    ),
                  );
                  final menus = _buildMenus(context);
                  return MenuShortcuts(
                    menus: menus,
                    isShellActive: () => ref.read(terminalActiveProvider),
                    child: Column(
                      children: [
                        AppTitleBar(menus: menus),
                        // Main content with menu bar
                        Expanded(
                          child: PlatformMenuBar(menus: menus, child: content!),
                        ),
                      ],
                    ),
                  );
                },
                child: UserActivityListener(child: _buildContent()),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Tells, once per release, that a newer FIDE is out, which the title
  /// bar's update button installs; listening checks for it at launch.
  void _announceUpdates() {
    ref.listen(appUpdateProvider.select((update) => update.value?.version), (
      _,
      version,
    ) {
      final context = _navigatorKey.currentContext;
      if (version == null || context == null) return;
      MessageBox.showInfo(
        context,
        ProjectStrings.appUpdateAvailable(AppName.short, version),
      );
    });
  }

  /// The welcome, wizard or project view the app is on, with the
  /// settings over it while they show.
  Widget _buildContent() {
    return Consumer(
      builder: (context, ref, _) {
        final view = ref.read(appViewProvider.notifier);
        final Widget content = switch (ref.watch(appViewProvider)) {
          AppViewState.createProject => CreateProjectScreen(
            onCancel: view.showWelcome,
            onOpenProject: view.loadProject,
          ),
          AppViewState.welcome => const WelcomeScreen(),
          AppViewState.mainLayout => const MainLayout(),
        };

        // Settings replace the view, which stays mounted so closing them
        // returns to it unchanged; it stops painting and animating, so the
        // settings show on the window's gradient and its tickers rest
        final settingsVisible = ref.watch(settingsVisibleProvider);
        return Stack(
          children: [
            Positioned.fill(
              child: TickerMode(
                enabled: !settingsVisible,
                child: Offstage(offstage: settingsVisible, child: content),
              ),
            ),
            if (settingsVisible)
              Positioned.fill(
                child: SettingsScreen(
                  menus: _buildMenus(context),
                  onClose: () => showSettings(ref.read, visible: false),
                ),
              ),
          ],
        );
      },
    );
  }

  /// The native menus; [context] must be under the app's navigator.
  List<PlatformMenuItem> _buildMenus(BuildContext context) {
    return NativeMenuBuilder(context: context, ref: ref).buildMenus();
  }

  /// Shows the Go to File palette over the loaded project's files.
  void _quickOpenFile() {
    AppCommand.quickOpen.run(_navigatorKey.currentContext ?? context, ref);
  }

  /// Shows each message [errors] receives with [show], then clears it, so
  /// the next one shows even when it reads the same.
  void _showErrors(
    SettableProvider<String?> errors,
    void Function(BuildContext context, String error) show,
  ) {
    ref.listen(errors, (_, error) {
      final context = _navigatorKey.currentContext;
      if (error == null || context == null) return;
      show(context, error);
      ref.read(errors.notifier).set(null);
    });
  }
}
