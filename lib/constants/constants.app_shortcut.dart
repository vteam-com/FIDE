part of 'constants.dart';

/// Keyboard shortcuts bound in more than one place, such as a menu item
/// and an app-wide alias; written as macOS has them, and turned into
/// Windows' and Linux's by [onPlatform].
class AppShortcut {
  /// Escape: close the bar, screen or dialog in front, or stop the task
  /// running.
  static const SingleActivator dismiss = SingleActivator(
    LogicalKeyboardKey.escape,
  );

  /// Return in a text field: run what it is typed for, such as the AI
  /// prompt's Send or the replace field's Replace.
  static const SingleActivator submit = SingleActivator(
    LogicalKeyboardKey.enter,
  );

  /// `/` typed alone in the AI prompt: show its tools.
  static const SingleActivator aiTools = SingleActivator(
    LogicalKeyboardKey.slash,
  );

  /// Run Command: find any command by name (as in VS Code).
  static const SingleActivator runCommand = SingleActivator(
    LogicalKeyboardKey.keyP,
    meta: true,
    shift: true,
  );

  /// Go to File: find a project file, or a command, by name (as in VS
  /// Code).
  static const SingleActivator quickOpen = SingleActivator(
    LogicalKeyboardKey.keyP,
    meta: true,
  );

  /// Space on a focused target: click it.
  static const SingleActivator press = SingleActivator(
    LogicalKeyboardKey.space,
  );

  /// Second key for [quickOpen].
  static const SingleActivator quickOpenAlias = SingleActivator(
    LogicalKeyboardKey.keyO,
    meta: true,
  );

  /// Open File: pick any file with the platform's file dialog.
  static const SingleActivator openFile = SingleActivator(
    LogicalKeyboardKey.keyO,
    meta: true,
    shift: true,
  );

  /// Zoom In: enlarge the whole UI one level.
  static const SingleActivator zoomIn = SingleActivator(
    LogicalKeyboardKey.equal,
    meta: true,
  );

  /// Second key for [zoomIn]: ⌘+, typed with Shift on most layouts.
  static const SingleActivator zoomInAlias = SingleActivator(
    LogicalKeyboardKey.equal,
    meta: true,
    shift: true,
  );

  /// Zoom Out: shrink the whole UI one level.
  static const SingleActivator zoomOut = SingleActivator(
    LogicalKeyboardKey.minus,
    meta: true,
  );

  /// Actual Size: reset the UI zoom.
  static const SingleActivator actualSize = SingleActivator(
    LogicalKeyboardKey.digit0,
    meta: true,
  );

  /// Save: write the active document to disk.
  static const SingleActivator save = SingleActivator(
    LogicalKeyboardKey.keyS,
    meta: true,
  );

  /// Close Document: close the active editor.
  static const SingleActivator closeDocument = SingleActivator(
    LogicalKeyboardKey.keyW,
    meta: true,
  );

  /// Find: search the active document.
  static const SingleActivator find = SingleActivator(
    LogicalKeyboardKey.keyF,
    meta: true,
  );

  /// Format File: format the active document with `dart format`, as
  /// VS Code's Format Document (⇧⌥F).
  static const SingleActivator formatFile = SingleActivator(
    LogicalKeyboardKey.keyF,
    alt: true,
    shift: true,
  );

  /// Find Next: the active document's next match.
  static const SingleActivator findNext = SingleActivator(
    LogicalKeyboardKey.keyG,
    meta: true,
  );

  /// Find Previous: the active document's previous match.
  static const SingleActivator findPrevious = SingleActivator(
    LogicalKeyboardKey.keyG,
    meta: true,
    shift: true,
  );

  /// Go to Line: move the caret to a line of the active document.
  static const SingleActivator goToLine = SingleActivator(
    LogicalKeyboardKey.keyG,
    control: true,
  );

  /// Go to Definition: show where the project declares the name at the
  /// caret (as in VS Code), as ⌘-clicking a name (Ctrl-clicking off macOS)
  /// does.
  static const SingleActivator goToDefinition = SingleActivator(
    LogicalKeyboardKey.f12,
  );

  /// Show Actions: open the light bulb's menu of what to do with the name
  /// at the caret (as VS Code's Quick Fix).
  static const SingleActivator showActions = SingleActivator(
    LogicalKeyboardKey.period,
    meta: true,
  );

  /// Go Back: show the file shown before the showing one (as in VS Code).
  static const SingleActivator goBack = SingleActivator(
    LogicalKeyboardKey.minus,
    control: true,
  );

  /// Go Forward: show the file Go Back left.
  static const SingleActivator goForward = SingleActivator(
    LogicalKeyboardKey.minus,
    control: true,
    shift: true,
  );

  /// Clear Terminal: erase the terminal's scrollback and screen, keeping
  /// the prompt line (as in macOS Terminal and VS Code).
  static const SingleActivator clearTerminal = SingleActivator(
    LogicalKeyboardKey.keyK,
    meta: true,
  );

  /// Hot Reload: apply the saved code to the running app, keeping its
  /// state (as in Android Studio).
  static const SingleActivator hotReload = SingleActivator(
    LogicalKeyboardKey.backslash,
    meta: true,
  );

  /// Hot Restart: restart the running app on the saved code, resetting
  /// its state.
  static const SingleActivator hotRestart = SingleActivator(
    LogicalKeyboardKey.backslash,
    meta: true,
    shift: true,
  );

  /// Refresh Git Status: reload the open project's Git state.
  static const SingleActivator refreshGitStatus = SingleActivator(
    LogicalKeyboardKey.keyR,
    meta: true,
    shift: true,
  );

  /// Quit: close the app.
  static const SingleActivator quit = SingleActivator(
    LogicalKeyboardKey.keyQ,
    meta: true,
  );

  /// Settings: show the settings screen.
  static const SingleActivator settings = SingleActivator(
    LogicalKeyboardKey.comma,
    meta: true,
  );

  /// Left panel: show or hide it.
  static const SingleActivator panelLeft = SingleActivator(
    LogicalKeyboardKey.digit1,
    meta: true,
  );

  /// Bottom panel: show or hide it.
  static const SingleActivator panelBottom = SingleActivator(
    LogicalKeyboardKey.digit2,
    meta: true,
  );

  /// Right panel: show or hide it.
  static const SingleActivator panelRight = SingleActivator(
    LogicalKeyboardKey.digit3,
    meta: true,
  );

  /// Show the left panel's next tab.
  static const SingleActivator nextLeftPanelTab = SingleActivator(
    LogicalKeyboardKey.digit1,
    control: true,
  );

  /// Show the right panel's next tab.
  static const SingleActivator nextRightPanelTab = SingleActivator(
    LogicalKeyboardKey.digit3,
    control: true,
  );

  /// Show the Explorer tab's Organized view.
  static const SingleActivator organized = SingleActivator(
    LogicalKeyboardKey.keyJ,
    meta: true,
    shift: true,
  );

  /// Show the left panel's Explorer tab.
  static const SingleActivator explorer = SingleActivator(
    LogicalKeyboardKey.keyE,
    meta: true,
    shift: true,
  );

  /// Show the left panel's Git tab.
  static const SingleActivator git = SingleActivator(
    LogicalKeyboardKey.keyG,
    control: true,
    shift: true,
  );

  /// Show the left panel's Search tab.
  static const SingleActivator search = SingleActivator(
    LogicalKeyboardKey.keyF,
    meta: true,
    shift: true,
  );

  /// Show the left panel's Packages tab (as VS Code's Extensions).
  static const SingleActivator packages = SingleActivator(
    LogicalKeyboardKey.keyX,
    meta: true,
    shift: true,
  );

  /// Show the left panel's Test tab.
  static const SingleActivator test = SingleActivator(
    LogicalKeyboardKey.keyT,
    meta: true,
    shift: true,
  );

  /// Show the left panel's Run & Debug tab (as in VS Code).
  static const SingleActivator runAndDebug = SingleActivator(
    LogicalKeyboardKey.keyD,
    meta: true,
    shift: true,
  );

  /// Show the right panel's Info tab.
  static const SingleActivator info = SingleActivator(
    LogicalKeyboardKey.keyI,
    meta: true,
    shift: true,
  );

  /// Show the right panel's Preview tab, as VS Code's Markdown preview.
  static const SingleActivator preview = SingleActivator(
    LogicalKeyboardKey.keyV,
    meta: true,
    shift: true,
  );

  /// Show the right panel's Strings tab, for localization.
  static const SingleActivator strings = SingleActivator(
    LogicalKeyboardKey.keyL,
    meta: true,
    shift: true,
  );

  /// Show the right panel's Analyzer tab, as VS Code's Problems.
  static const SingleActivator analyzer = SingleActivator(
    LogicalKeyboardKey.keyM,
    meta: true,
    shift: true,
  );

  /// Show the right panel's AI tab.
  static const SingleActivator ai = SingleActivator(
    LogicalKeyboardKey.keyA,
    meta: true,
    shift: true,
  );

  /// Continue: resume the paused app until the next breakpoint (as in
  /// VS Code).
  static const SingleActivator debugResume = SingleActivator(
    LogicalKeyboardKey.f5,
  );

  /// Pause the app debugged.
  static const SingleActivator debugPause = SingleActivator(
    LogicalKeyboardKey.f6,
  );

  /// Toggle Breakpoint at the editor's caret line.
  static const SingleActivator toggleBreakpoint = SingleActivator(
    LogicalKeyboardKey.f9,
  );

  /// Step Over: run the paused app to the next line.
  static const SingleActivator debugStepOver = SingleActivator(
    LogicalKeyboardKey.f10,
  );

  /// Step Into: run the paused app into the call on its line.
  static const SingleActivator debugStepInto = SingleActivator(
    LogicalKeyboardKey.f11,
  );

  /// Step Out: run the paused app until its function returns.
  static const SingleActivator debugStepOut = SingleActivator(
    LogicalKeyboardKey.f11,
    shift: true,
  );

  /// Second keys of menu shortcuts, by the menu item's own shortcut.
  static const Map<SingleActivator, SingleActivator> aliases = {
    quickOpen: quickOpenAlias,
    zoomIn: zoomInAlias,
  };

  /// The keys off macOS of the shortcuts whose own, ⌘ turned into Ctrl,
  /// would be another's there, or the shell's: VS Code's on Windows and
  /// Linux where it has some.
  static const Map<SingleActivator, SingleActivator> _offMacOS = {
    findNext: SingleActivator(LogicalKeyboardKey.f3),
    findPrevious: SingleActivator(LogicalKeyboardKey.f3, shift: true),
    goBack: SingleActivator(LogicalKeyboardKey.arrowLeft, alt: true),
    goForward: SingleActivator(LogicalKeyboardKey.arrowRight, alt: true),
    clearTerminal: SingleActivator(
      LogicalKeyboardKey.keyK,
      control: true,
      shift: true,
    ),
    nextLeftPanelTab: SingleActivator(LogicalKeyboardKey.digit1, alt: true),
    nextRightPanelTab: SingleActivator(LogicalKeyboardKey.digit3, alt: true),
  };

  /// Whether the platform's command key is ⌘, as on macOS; Ctrl elsewhere.
  static bool get usesCommandKey =>
      defaultTargetPlatform == TargetPlatform.macOS;

  /// The keys running [shortcut] on this platform: itself on macOS; its
  /// own keys elsewhere when it has some, else Ctrl in place of ⌘.
  static SingleActivator onPlatform(SingleActivator shortcut) {
    if (usesCommandKey) return shortcut;
    final own = _offMacOS[shortcut];
    if (own != null) return own;
    return shortcut.meta
        ? SingleActivator(
            shortcut.trigger,
            control: true,
            shift: shortcut.shift,
            alt: shortcut.alt,
          )
        : shortcut;
  }

  /// Whether a shell reads [keys] itself, so they stay the terminal's
  /// while it is active: Ctrl and one key other than a digit, such as
  /// Ctrl+W, which deletes a word.
  static bool isShellKey(SingleActivator keys) =>
      keys.control &&
      !keys.shift &&
      !keys.alt &&
      int.tryParse(keys.trigger.keyLabel) == null;

  const AppShortcut._();
}
