# FIDE - [F]lutter [I]ntegrated [D]eveloper [E]nvironment

<img src="assets/app.svg" alt="FIDE Logo" width="128" align="left" hspace="24" vspace="8" />

FIDE is an open-source, opinionated IDE for Flutter development, built in Flutter. It is not a general-purpose editor: every panel is designed around a Flutter project, and code quality is part of the workflow, measured by [fCheck](https://github.com/vteam-com/fCheck) and assisted by a local AI model that never sends your code to the cloud.

<br clear="left"/>

![FIDE showing a project overview with its fCheck score](docs/screenshots/overview.png)

**Contents:** [Screens](#screens) · [Download](#download) · [Philosophy](#philosophy) · [FIDE and fCheck](#fide-and-fcheck) · [Features](#features) · [Getting Started](#getting-started) · [Releasing](#releasing) · [Contributing](#contributing)

## Screens

FIDE has a left panel (Explorer, Search, Git, Packages, Test and Run & Debug), the editor in the center, and a right panel (Info, Preview, Strings, Analyzer and AI). Each screenshot below shows FIDE open on its own repository.

| | |
| --- | --- |
| **Project overview**: shown when no file is open: every check with its progress from the moment the project opens, then the quality score, the errors, warnings, lints and actions, each item opening its fix, what is all good, then the code's figures<br>![Project overview](docs/screenshots/overview.png) | **Editor**: the folder tree with the open file's outline and widget tree, the code with live errors, and what the caret is on in the Info panel<br>![Editor](docs/screenshots/editor.png) |
| **Analyzer**: refactoring reviews (File Layout, Repeated Widget Settings) that FIDE's own code fixes in one click, without the AI<br>![Analyzer panel](docs/screenshots/analyzer.png) | **Run & Debug**: clean, build, run, profile and debug for each platform, with its breakpoints and watch expressions<br>![Run panel](docs/screenshots/run.png) |
| **Git**: changed files, each opening on its diff, then staging, committing and recent commits<br>![Git view](docs/screenshots/git.png) | **AI**: a local model working like a terminal session, editing the project files itself<br>![AI panel](docs/screenshots/ai.png) |

## Download

[![Latest release](https://img.shields.io/github/v/release/vteam-com/FIDE)](https://github.com/vteam-com/FIDE/releases/latest)

| Platform | Latest build |
| --- | --- |
| macOS | [FIDE-macos.zip](https://github.com/vteam-com/FIDE/releases/latest/download/FIDE-macos.zip) |
| Windows | [FIDE-windows.zip](https://github.com/vteam-com/FIDE/releases/latest/download/FIDE-windows.zip) |
| Linux | [FIDE-linux.tar.gz](https://github.com/vteam-com/FIDE/releases/latest/download/FIDE-linux.tar.gz) |

### Install

FIDE drives the Flutter SDK installed on your computer instead of bundling one: install the [requirements](#requirements) first. Then unpack the build for your OS:

- **macOS**: move `FIDE.app` to **Applications** and open it. The build is signed and notarized by Apple, so macOS only asks you to confirm opening an app downloaded from the Internet.
- **Windows**: unzip it into a folder you own and run `fide.exe`. The build isn't signed yet: when Windows protects your PC, pick **More info › Run anyway**.
- **Linux**: untar it into a folder you own and run `bundle/fide`. On Homebrew for Linux, install it with:

  ```sh
  brew tap vteam-com/fide https://github.com/vteam-com/FIDE
  brew install vteam-com/fide/fide
  ```

To run FIDE from its source code instead, see [Getting Started](#getting-started). What changed in each release is in [CHANGELOG.md](CHANGELOG.md).

### Updates

FIDE keeps itself up to date. It looks for a newer release at launch and every four hours; when one is out, it tells you and shows an update button in the title bar, beside Settings. Click it when you're ready: FIDE downloads the new build, saves your open files, quits, and restarts updated. **Settings › Updates** shows the version you run and checks again on demand.

FIDE replaces itself where it is installed, which is why [Install](#install) puts it in **Applications** or a folder you own: macOS runs an app opened from **Downloads** from a read-only copy. FIDE run from its source code never updates itself: Git does.

## Philosophy

- **Flutter first**: the project tree, run targets, tests, localization and quality checks all understand Flutter projects
- **Quality built in**: fCheck scores the project and lists what to fix, and FIDE fixes what it can by itself
- **Deterministic before AI**: mechanical refactorings run as instant quick fixes; the local model only gets what code cannot decide
- **Private by default**: analysis runs locally, and the AI runs on your machine through [Ollama](https://ollama.com)
- **Open source**: community-driven, with transparent development

## FIDE and fCheck

[fCheck](https://github.com/vteam-com/fCheck) is a companion project: a fast, local quality analyzer for Flutter and Dart that scores a project from 0 to 100% across code size, dead code, documentation, duplicate code, hardcoded strings, layers, magic numbers, localization and more. It runs as a CLI and as a Dart package.

FIDE uses fCheck as a Dart package (`package:fcheck/fcheck.dart`). fCheck is the brain, and FIDE is the workbench:

| fCheck finds | FIDE does with it |
| --- | --- |
| The project score and each analyzer's deduction | Shows them in the **Project Overview** and the **Info** panel, with the best practice behind each issue |
| Each finding's file and line | Opens the finding in the editor |
| Hardcoded strings, their role and their `BuildContext` | **Quick fixes**: moves user-facing strings into ARB files and replaces them with localization lookups, or turns lookup keys into named constants |
| Files declaring more than one public class | **Split Classes** makes each widget's public `State` private and moves every other public class into its own file, updating imports across the project |
| Missing and out-of-sync translations | The **Localize** panel translates ARB keys in small batches with the local model |
| Duplicate code, the largest classes, the most coupled files, layer violations | **D.R.Y.** and **S.O.L.I.D.** reviews in the AI panel, which send the model only that focused context, not the whole `lib` folder |

FIDE never reimplements analysis. When FIDE needs a new finding or metric, it is added to fCheck first, kept general for all of fCheck's users, and then used by FIDE.

An analysis still being evaluated can start in FIDE, written the way fCheck's analyzers are, and moves into fCheck once it proves its value: today the Analyzer tab's **File Layout** and **Repeated Widget Settings**, and the **Color contrast** and **Widget States** checks.

FIDE holds itself to the same standard: its own code must score 100% with `fcheck --strict` and pass fCheck's layers check, with no file skipping it (see `tool/check.sh`, and CI on every push and pull request).

## Features

### Project and editing

- **Project explorer** with several views
  - **Folders**: the classic file tree
  - **Organized**: the project grouped by role: Root, Lib, Tests, Assets, Platforms, Output; a file declaring more than one public class shows how many, and a click splits it (see **One class per file**)
  - **Layers**: the folders ranked by their dependencies, with the imports between their files
  - **Rename** a file or folder from its menu: every `import`, `export` and `part` naming its Dart files points at the new name across the project, as the File Layout review's moves do, and an open tab follows it
- **Command palette**: ⌘P finds a file or a command by name in one box: every menu item, the Run & Debug tab's builds and runs on the platform picked there, and the Test tab's runs, each under the name its button has, with where it is and its keys; only what can start now is listed. ⇧⌘P searches the commands alone
- **Code editor** with Dart syntax highlighting, search and replace, go to line, side-by-side diffs and image preview, layered files (OpenRaster `.ora`, Photoshop `.psd`) included, decoded by [fPaint](https://pub.dev/packages/fpaint)
- **Code completion and live errors** from the Dart SDK's own analysis server (`dart language-server`), run on your machine: completions as you type, the parameters of the call you type, and the problems of the code as typed, unsaved edits included, underlined before you save, beside fCheck's findings
- **Go to Definition**: ⌘-click a name (Ctrl-click on Windows and Linux), or press F12, to jump to where the project declares it: a class, constructor, method, field, variable, parameter or import prefix, resolved by the Dart analyzer rather than matched by text, unsaved edits included; **Go Back** returns to the file you came from
- **Audio editor** for sound files (WAV, MP3, Ogg, M4A, AAC, FLAC): play and stop, trim on the waveform, change the speed without changing the pitch and the pitch (±12 semitones) without changing the speed, then save over the file in its own format. WAV is handled natively; other formats convert through `afconvert` (built into macOS) or `ffmpeg`, which saving MP3 and Ogg needs
- **Outline** of the selected file, right under its row in the Organized and Folder trees (click the file again to fold it): a Dart file's classes and members, with how many callers each has, a Markdown file's headings, a YAML file's keys. Under the `build` the cursor is in (any function returning widgets) unfolds its **widget tree**: every widget nested under the parent whose slot it fills (`child`, `children`, `body`, `appBar`, `title`, builders, ...), through `if`, `for`, `?:` and `.map(...)`, with helper calls such as `_buildHeader()` and widget variables marked as references; other functions show how many widgets they build. The cursor highlights its path down the tree, and a click jumps to the entry. Each widget's menu, on its ⋯ button under the cursor or a right-click, reshapes the tree in one step, without the AI: **Wrap with** Padding, Center, Expanded, SizedBox, Column, Row, Stack, Builder or any widget you name; **Remove Widget**, its child or children taking its place; **Swap with Parent**; and **Move Up** or **Move Down** among the widgets of its list. The file is saved and formatted, and the caret lands on the widget edited
- **Preview** of the current file's `@Preview` widgets, live as you save: FIDE runs them headless on the Dart VM (so `dart:io` and assets work), streams each frame into the panel, on the same Transparent / Black / White / Rainbow backdrop picked for images, and forwards your clicks and scrolls. Switch it to **Project** to list every preview of the project, collapsed and filterable: only the one you expand is rendered, so it scales to any number of previews. A preview whose code sets no size is sized to its content; its width and height are each **Auto** or fixed, your choice: click either to switch, or drag the grips on the right of and under the preview to resize it in 10-px steps, then **Fix Size** writes what you picked into its `@Preview(size: ...)` (`Size(w, h)`, `Size.fromWidth`, `Size.fromHeight`, or no size). For a file without previews, **Generate Previews** writes them, with sample values picked from each parameter's type; the AI writes those that need model objects
- **Search** across the project
- **Terminal** opened in the project folder

### Build, run and test

- **Run**: build, run, debug and clean for each supported platform, with clickable `path:line:column` links in the output
  - **Add Platform** and **Remove Platform**: the platform picked is added in a click, its native project made by Flutter and nothing else of yours touched, or removed once you confirm, told first which files Git could not bring back, such as a signing key
  - **Performance**: **Record Frames** charts how long each frame of the app takes, the slow ones marked; while debugging, click a frame to see which of your widgets it rebuilt, how many times, and open the line creating each. **Profile** runs the app in profile mode, to measure its real frame times
  - **Hot reload**: while **Run Debug** runs, each save hot reloads the app, and restarts it when a change can't be hot reloaded; **Hot Reload** and **Hot Restart**, beside its Stop and in the **Run** menu, apply the saved code at once, and their compile errors feed the AI's **Fix Build**
- **Packages**: the project's direct and developer dependencies, each opening its pub.dev page, flagged when outdated, held back or unused, with **Upgrade**
- **Test**: run the project's tests, every one or only the unit or widget tests; **Run All Tests** also measures line and branch coverage, counting the files no test imports at 0%; **Run Affected Tests** runs only those the uncommitted changes can break, followed through imports, measuring the changed files again, and every test when a change can't be followed so (`pubspec.yaml`, an asset, a translation). A run shows live how many tests passed and failed and how far it is, then each failure with what was expected and found, its test a click away, **Fix Errors** and **Run Failed Tests**
- **Coverage**, the Test tab's second sub tab: the share of lines the tests ran and of branches they entered, when it was measured, the files changed since and the code left out by `coverage:ignore` comments, then **Quick Wins**, the gaps code closes at once with the coverage it leads to: **Remove Dead Code** for code nothing uses, **Ignore in Coverage** for entry points and **Write Widget Tests** for widgets no test pumps (written by code, each widget built as its preview is); then **Left to Cover**, the folders furthest behind first, their files and their gaps a click away, each with **Write Test**, by the local AI, kept only once it compiles, passes and is measured to run those lines (code says at once when they are for another operating system). The coverage updates as soon as a test is written, no full run needed, and the gap closed stays in place, marked covered. The editor marks the lines no test ran in the gutter, shows the file's coverage in its status bar, and offers **Write Test** and **Ignore in Coverage** in the caret's ⌘. menu
- **Create project**: a three-step wizard for new Flutter apps

### Quality and localization

- **Project overview**: icon, version, fCheck score, code size, platforms, tests, coverage (with **Review**, opening the Test tab's Coverage) and translations, shown when no file is open
- **Info panel**, the right panel's first tab, about what is selected in the center, never the project itself: the selected file's path and actions (and an image's dimensions, color mode, transparency and dominant colors); the quality issues found on the cursor's line, with their fixes; the declaration under the cursor with its **callers** and what it **calls** in the project, each a click away; the live **preview** of the widget class the cursor is in, when it has a `@Preview`; with nothing selected, the files opened last
- **One class per file**: a file declares one public class, named as the file. A stateful widget is two classes, the widget and the `State` its `createState()` makes: the `State` is part of its widget, not a class of its own, so it lives in the widget's file, private (`_FooState`), and the pair counts as one class; a `State` other files reach by name, through a `GlobalKey<FooState>` as Flutter's `FormState` is, stays public beside its widget. The issue in the overview lists each file breaking the rule and explains it; **Split Classes**, on that issue or on a file's count in the Organized view, makes each widget's public `State` private and moves every other public class but one into its own file, a stateful widget with its `State`, updating imports across the project, without the AI. A file starting with `// ignore: fcheck_one_class_per_file`, before any code, is left as it is by fCheck and Split Classes alike, and counts as a bypassed check
- **Widget States**: each stateful widget's `State` out of place, among the quality issues (the overview, the Test tab's Quality view and the title bar's light bulb), at a cost to the score: a `State` apart from its widget, in a part file or a file of its own, and a public one no other file of the app names. A widget's `State` is private to its widget, so a test reaching into it, `tester.state<FooState>(…)`, `widget.createState()` or a variable holding it, is wrong: each such test line is an error under **Tests reaching into States**, explaining why and how to check the widget instead (what it shows, the callbacks it calls, acting as a user does). **Fix States** fixes both in one click, without the AI: it moves each `State` beside its widget, deleting the part file it empties; moves out of it the methods tests call that use nothing of it, as top-level functions the tests then call directly, so their checks stay; removes from the tests every other statement reaching into it, with a test, `setUp` or group left empty and the imports no longer used; and makes it private, its widget declaring `State<Foo> createState()`, refusing any change that wouldn't compile. End a `State`'s line, or start its file, with `// ignore: fcheck_widget_state` to leave it as it is, to the check and Split Classes alike
- **Changes across the project**, a quick fix, Split, Move or Fix, block the app while they run, so nothing edits the files meanwhile: a dialog over a dimmed window shows the step they're at, such as `Fixing the States of camera_screen.dart (2 of 3)`, with **Cancel**, which stops them before the next file is written, leaving no file half changed
- **Analyzer panel**, the right panel's refactoring reviews, each with the changes FIDE's own code makes, no AI involved; its tab's badge counts what the reviews it ran found, files to move and repeated settings, kept current as you save. Each review sits in its own sub-tab with its count, and **Copy** puts its findings on the clipboard as Markdown, to share with a team or another AI:
  - **File Layout**: the files outside the folder their kind belongs in: screens and pages (widgets building a `Scaffold`, or opened as a route) in `lib/views`, widgets reading no app state, even through what they import, in `lib/widgets`, and plain Dart types, without Flutter, I/O or async code, in `lib/models`. **Move** moves a file there with its parts, or **Move All** a whole kind, pointing every `import`, `export` and `part` naming it at its new place across `lib`, `test` and the rest of the project. A file already in a folder named for its kind, at any depth, stays; start a file with `// ignore: fcheck_file_layout` to keep it where it is. No move adds a Layers issue: fCheck judges the layout each move would make, so a move takes along the files that would otherwise add one (files the review moves anyway, or helpers only the moved files use) and says which issues it fixes; a file that can't move without adding one says which, and **Move All** moves as many of a kind as go together
  - **Repeated Widget Settings**: the widget settings the code writes more than once, with **Fix** to use a shared widget or constant, or to call the project's own helper function that already builds the widget so; a value written the same everywhere is flagged only where the theme could set it, and a named constant or a different style is not counted as drift; each place is named after its class, a widget's `State` after its widget, and shows whether it is in a view or a widget, with File Layout's glyphs, told apart as File Layout does, never by folder
- **Strings panel**: checks the spelling, sets up `gen-l10n`, lists each ARB key with its translations, and translates missing keys with the local model
- **Accessibility**: each text and icon color the code gives, and each on-color of the project's color schemes, judged against what it is drawn on in every theme the app renders, at WCAG 2 level AA. The overview's Accessibility card shows the share that reads; its view counts the elements judged by kind and contrast range, shows the color scheme of each theme and where it is defined, and lists every color the code writes, the most used first. Colors that fall short are listed with their file and line among the quality issues and lower the score; end a line with `// ignore: fcheck_color_contrast` to skip it

### Git

- Stage and unstage single files or everything
- A file moved or renamed, staged or not, is one row, `new path ← old path`, not a deletion and a new file: its line counts and diff compare it with where it came from, and Stage, Unstage and Discard act on both ends
- Commit, push and pull
- View diffs and recent commits; each change of a file's diff has its own **Stage Change** (**Unstage Change** once staged) and **Discard Change**, so unrelated edits of one file go in separate commits
- **Resolve merge conflicts** in the editor: a bar atop the file steps through its conflicts, each resolved with **Keep Ours**, **Keep Theirs** or **Keep Both**, and **Merge Imports** settles at once those made of imports alone, importing what either branch does; every resolution can be undone

### AI assistant

The AI panel works like a terminal session: your prompts, the model's Markdown replies and each tool step in one transcript. You can select text across messages and copy any entry to the clipboard.

| Action | What it does |
| --- | --- |
| Ask AI | Answers questions and makes the changes you ask for (explain, write or reshape code), with the selected file as context |
| Fix Build | Fixes the errors of the last failed build: code repairs those with a single right fix (a missing import, a file moved, a rename left half done, a typo), the model the rest; what the model changed is put back when the same errors are left |
| D.R.Y. Review | Reviews the duplicate code fCheck found |
| S.O.L.I.D. Review | Reviews fCheck's largest and most coupled code against SOLID |

When you ask for a change, the AI edits the project files itself instead of replying with code to paste. What FIDE's own code knows, it hands to the AI instead of leaving it to read file after file: the problems its analyses found (typos, dead code, hardcoded text, outdated packages, code no test runs, ...), who uses a declaration, what depends on a file; and what code can do, such as a rename, a spelling corrected everywhere, a platform added or a quick fix, the AI calls rather than edits by hand. FIDE installs Ollama, starts it and downloads the model for you. See [AI_SETUP.md](AI_SETUP.md).

### Layout

- Left, center, bottom and right panels, each shown or hidden; ⌥-click a panel toggle, or click the active tab of the left or right panel again, to show it large
- Light, dark and system themes, with whole-UI zoom
- Recent projects on the welcome screen
- Native builds for macOS, Windows and Linux

| macOS | Windows and Linux | Action |
| --- | --- | --- |
| ⌘P / ⇧⌘P | Ctrl+P / Ctrl+Shift+P | Find a file or a command, or a command alone |
| ⌘1 / ⌘2 / ⌘3 | Ctrl+1 / Ctrl+2 / Ctrl+3 | Show or hide the left, bottom and right panels |
| ⌃1 / ⌃3 | Alt+1 / Alt+3 | Show the next left or right panel tab |
| ⇧⌘I / ⇧⌘V / ⇧⌘L / ⇧⌘M / ⇧⌘A | Ctrl+Shift+I / V / L / M / A | Show the Info, Preview, Strings, Analyzer or AI tab |
| ⌘+ / ⌘- / ⌘0 | Ctrl++ / Ctrl+- / Ctrl+0 | Zoom in, out, or back to 100% |
| ⌘\ / ⇧⌘\ | Ctrl+\ / Ctrl+Shift+\ | Hot reload or hot restart the app Run Debug runs |

All shortcuts are listed in **Settings**.

## Getting Started

1. Clone this repository
2. Run `flutter pub get`
3. Run `flutter run -d macos` (or `windows`, `linux`)
4. Open a Flutter project folder, or create a new one

## Building

- macOS: `flutter build macos`
- Windows: `flutter build windows`
- Linux: `flutter build linux`

## Releasing

Pushes to `main` only run the tests. To ship the code in its current state, from an up-to-date `main` with no pending changes:

```sh
tool/release.sh patch   # or minor, major, or an exact version such as 1.2.0
```

The script sets the new version in `pubspec.yaml` (the build number goes up by one) and adds the release to [CHANGELOG.md](CHANGELOG.md), one line per commit subject since the last release, which it shows before you confirm. It then runs the analyzer, the tests, `fcheck --strict` and a macOS build, commits the version and the changelog, tags them `v1.2.0` and pushes both, with any commits of `main` not pushed yet; it stops at the start when `origin/main` has commits you haven't pulled. If any step fails, both files are put back and nothing is committed. A release tag found only on your machine, never pushed, is left over from an earlier try: the release moves it.

The pushed tag starts the Release workflow, which checks that the tag matches `pubspec.yaml`, tests the code, builds it for macOS, Windows and Linux, [signs and notarizes](#signing-the-macos-build) the macOS build, and publishes the three builds as the latest GitHub Release, which the [Download](#download) links serve as soon as the workflow ends, and which running FIDEs then offer to [update](#updates) to. It then deletes the older releases (their tags stay), so GitHub stores only the latest build. To try a release first, run the Release workflow from the Actions tab: it builds any branch and keeps the builds as workflow artifacts, without making a release. Each Release run deletes the build artifacts of the runs before it.

### Signing the macOS build

The Release workflow signs the macOS app with a Developer ID certificate and has Apple notarize it, so macOS opens it without asking to allow it in Privacy & Security; the macOS build fails when the secrets below are missing. To set them up once, with a paid Apple Developer account:

1. **Developer ID certificate** (only the team's Account Holder can create one): in Xcode › Settings › Accounts, select the team, click **Manage Certificates…**, then **+ › Developer ID Application**. In Keychain Access › My Certificates, right-click **Developer ID Application: …** and export it, with its private key, as a `.p12` file protected by a password.
2. **Notarization key**: in [App Store Connect › Users and Access › Integrations](https://appstoreconnect.apple.com/access/integrations/api), generate a Team Key with the Developer role and download its `AuthKey_<KEY ID>.p8` (Apple offers the download only once). Note its Key ID and the Issuer ID shown above the keys.
3. **Repository secrets**, from the repository folder:

   ```sh
   base64 -i DeveloperID.p12 | gh secret set MACOS_CERTIFICATE
   gh secret set MACOS_CERTIFICATE_PASSWORD          # asks for the .p12 password
   gh secret set APPLE_API_KEY < AuthKey_<KEY ID>.p8
   gh secret set APPLE_API_KEY_ID --body <KEY ID>
   gh secret set APPLE_API_ISSUER_ID --body <ISSUER ID>
   ```

Then run the Release workflow from the Actions tab to try the signing out before the next release. Apple shows the certificate's expiration date when it creates it: before then, make a new one and update the two `MACOS_CERTIFICATE` secrets (builds signed before stay valid).

## Requirements

- Flutter SDK (Dart `^3.13.7`)
- Git, for the Git view
- [Ollama](https://ollama.com), only for the AI and translation features; FIDE can install it for you

## Contributing

Contributions are welcome. Please:

1. Open an issue first to discuss what you'd like to change
2. Follow the rules in [AGENTS.md](AGENTS.md)
3. Run `tool/check.sh` before opening a pull request: analyze, the layers check, tests and an fCheck score of 100%

To refresh the screenshots, run `tool/screenshots.sh` on macOS: it opens this repository in FIDE and saves each view to `docs/screenshots`.

## Architecture

fCheck draws the project's structure, refreshed at each release by `tool/release.sh`. FIDE's folders and their dependencies:

![FIDE folders, drawn by fCheck](fcheck_folders.svg)

Lines of code per file:

![FIDE lines of code, drawn by fCheck](fcheck_loc.svg)

## Support

If FIDE helps you, you can support its development:

[![Sponsor on GitHub](https://img.shields.io/badge/Sponsor-GitHub-ea4aaa?logo=githubsponsors&logoColor=white)](https://github.com/sponsors/vteam-com) [![Buy Me a Coffee](https://img.shields.io/badge/Buy%20me%20a%20coffee-FFDD00?logo=buymeacoffee&logoColor=black)](https://buymeacoffee.com/vteam)

## License

This project is licensed under the MIT License.
