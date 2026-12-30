# Rules

FIDE is an offline, secure, private and fast IDE built in Flutter for Flutter/Dart projects. The rules below hold everywhere; each area file under `docs/agents/` holds the full rules of one area and binds as this file does: read it before working on its area (see Area rules).

## Checks, at every step

- no magic numbers; document every public class, method and function
- `fcheck --strict` scores 100%; `fcheck --fix` can reformat unrelated files: revert what it changes outside the task
- `dart analyze` is clean (no error, warning or info) across lib, test and integration_test at every step, not only at the end: a change renaming, moving or removing a name migrates every use (imports included) in the same step, so the tree never sits broken, even while several agents work in parallel
- the layers check always runs and always passes, on every `tool/check.sh` (its Layers step) and in the tests: `test/fide_layers_test.dart` fails when `.fcheck` turns fCheck's layers analyzer off, a file skips it (`// ignore: fcheck_layers`) or an import goes against the layers, which the score alone can't tell; never weaken that test to get past it
- CI runs `dart analyze`, `fcheck --strict` (through `tool/fcheck.sh`, the pinned version `tool/check.sh` and `tool/release.sh` run too) and the tests on every push and pull request

## DRY

- before writing code, look for an existing widget, helper or constant to reuse ([shared-blocks.md](docs/agents/shared-blocks.md) lists them); extract shared code instead of copying it
  - widget configuration too: the same Flutter widget (`TabBar`, bordered `Container`, `TabBarView`, …) set up alike in more than one file is one shared widget under `lib/widgets/`
  - review across files and folders, not one file or diff: list every place a widget is built and compare the calls; UI that should look alike but renders differently is duplicated code that drifted
  - when UI code differs only by a few attributes (color, radius, padding, icon size, divider color, …), remove the differences rather than adding parameters; keep the base blocks simple and few, no snowflake or one-off variants
  - the same content on two surfaces is one widget that fits its width (a quality issue is one `IssueRow`, in the overview's Worth a look and the Test tab's Quality view alike)
  - features too: list every user-facing action (button, menu item, command) across all panels and compare what each does; two actions doing the same job under different names, widgets or services are duplicates: keep one

## Code

- code smells tools miss are rules too:
  - one way to tell a widget from a `State` (`WidgetStates` / `WidgetKinds`, resolving supertypes), one set of app widget names, one set of framework names; never a name suffix, a regex or `content.contains`
  - Dart source is read and rewritten through the analyzer's AST (`ParsedSourceFile`, directives, `NameUses`), never regex; `lib` is parsed once per analysis and handed on, never read again by a helper
  - one text edit type (`TextEdit`, offset, length, replacement) and one `applyAll`; one listing of the project's files (`ProjectFileWalker`)
  - catch only the exceptions expected (`ProcessException`, `IOException`, `FormatException`, …), logging what is dropped; never `catch (_)` turning a programming error into a silent empty result
  - no lint suppression left once the code no longer needs it; no `ignore_for_file` hiding `use_build_context_synchronously`: check `mounted`
  - Riverpod's current API only: `Notifier` / `AsyncNotifier`, never the legacy `StateNotifier` / `StateProvider`; a provider's dependencies read with `ref.watch`, so a refreshed one refreshes its dependents
  - state is immutable values replaced on change, never an object changed in place behind a provider
  - a class does one job: a service over ~400 lines, a method over ~60 or a public record standing in for a type is split or named; options passed together are one value (`SearchOptions`), not boolean flags
  - UI text in `AppStrings` or its area classes, parts of the same library (`lib/constants/app_strings.<area>_strings.dart`): `AiStrings`, `AnalyzerStrings`, `EditorStrings`, `GitStrings`, `LocalizationStrings`, `PackageStrings`, `ProjectStrings`, `QualityStrings`, `RunStrings`, `TestStrings`; a string is added once, in the area owning it, one several areas share (a counted noun, Copy, Close, `factSeparator`) in `AppStrings`, an existing constant with the same text reused; identifiers (HTTP verbs, git refs, file names) in `DataKeys`
- widgets render; computation (a diff, an audio edit, a task's orchestration) lives in a service or a kept provider the widget reads; a `build` method stays short, its parts named widgets
- dialogs live in `lib/dialogs`, one per file; `app_dialog.dart` stays a shared block in `lib/widgets`
- a stateful widget is two classes in one file: the widget and its private `State` (`_FooState`), part of the widget, never a class of its own; every part of FIDE treats them so, through `WidgetStates` ([widget-states.md](docs/agents/widget-states.md))
- the open project is one state (`OpenProject`, written at once through `openProjectProvider`), everything per project derived from it, a listener that must fire at once on a switch listening to `openProjectPath` / `openProjectLoaded`; switching projects resets all per-project state: the AI chat (stopping its running task first, so it never edits the old project nor answers in the new one's chat), the last build errors, the queued preview jobs
- a long task a newer request supersedes is dropped, never finished late: each start takes an id (a generation, a cancel token), and a finish, reply or job from an older id changes nothing, checked before each step a queue runs (`SupersedingJobs`), so clicking through files reloads once, for the last
- what the user types survives switching tabs: a draft (the commit message) and the work it started (the AI commit message) live in a kept provider, never in a panel's `State`
- every external command launches through `ProcessRunner`, never `Process.run` / `Process.start` elsewhere: opened from the Dock or Finder, FIDE has launchd's minimal `PATH`, so `ProcessRunner` sets the login shell's (`LoginShellEnvironment`) and finds a bare command name on it (`ExecutablePath.resolve`), as `Process.start` looks names up on FIDE's own `PATH`: `which ollama` found it while `ollama serve` failed with "No such file or directory"
- performance:
  - nothing project-wide runs on the UI isolate (reading or parsing every file, a walk statting each one, a large JSON decode: `Isolate.run` or a `KeptIsolate`); an analysis resolving the project reuses the kept resolution (`ResolvedCodeRunner`), never resolving from scratch
  - a value a provider publishes compares by value (`==`, an empty list `const []`), and a dependent watches a source's value (`lastValueOf`, `select`), never its whole `AsyncValue`, so a run ending with the same result rebuilds nothing
  - a widget watching a tab's badge or ring, a streaming draft or a caret is a small widget of its own, never the panel around it; a list that may be long is lazy (`PanelScrollView.builder`, `revealLazyRow`); per-line or per-finding lookups go through an index built once per value (`QualityIssueIndex`), never a scan of every finding

## fCheck, quick fixes and the AI

- fCheck (package `fcheck`, repo `../fcheck`) is the brain for analyzing Flutter/Dart projects; FIDE consumes its public API (`package:fcheck/fcheck.dart`) and never reimplements analysis
  - never change fCheck's source (code, tests, docs) without the user's authorization: the user reviews every fCheck change
  - when FIDE needs a new finding or metric, propose the fCheck change to the user first (it has its own users, so keep it general); only once authorized, add it to fCheck and use it from FIDE
  - never import `package:fcheck/src/...`; export what FIDE needs from fCheck instead
  - `AnalyzeFolder.analyze()` is synchronous: run it with `Isolate.run`
  - FIDE is the testing base: a new analysis is built and proven in FIDE, written as fCheck's analyzers are (plain Dart without Flutter, parsed code, `// ignore: fcheck_<name>` comments), and moves to fCheck whole once the user decides it has proven its value, FIDE then reading it from fCheck ([analyses.md](docs/agents/analyses.md))
- FIDE is strictly for Flutter/Dart projects, so it knows the whole context: a finding's fix is one click of deterministic code doing every step (moving, renaming, rewriting callers and tests, removing what goes, imports included) across `lib` and the tests, checked to compile, never a sequence of clicks, hand edits or the AI
- always prefer imperative, deterministic code over the AI, to discover what is wrong with a project as much as to fix it: faster, cheaper, debuggable and the same each time, where the local model is slow and far from perfect; leave the AI only what code cannot decide or rewrite ([quick-fixes.md](docs/agents/quick-fixes.md))
  - discovering: a problem of a project, or a question about its code, that an analysis, a graph or an index can answer is answered by code reading every file, never by the AI reading some; a kind of problem only the AI or a reader finds is an analysis FIDE lacks: write it ([analyses.md](docs/agents/analyses.md))
  - fixing: before offering Fix with AI for a new kind of finding, look for the code fix first; when the AI fails at a task, the answer is code doing it, not a better prompt
  - helping the AI with what is left: what FIDE's code knows or does is a tool the agent calls, running the very service the UI runs, never a second one, so the model only picks, judges and words; a new analysis or fix reaches the agent in the change adding it ([ai.md](docs/agents/ai.md) says how, and when a request is offered it)
- AI is private, local and fast: it runs only on the local Ollama model, offline, and the code never leaves the computer; no cloud or remote AI provider, Ollama's cloud models and Claude (through Ollama or Claude Code) included: tried or asked for, and turned down, as FIDE stays offline, secure and private
  - never regress the local AI's speed or judgment: an AI change keeps the rules and reference timings of [ai.md](docs/agents/ai.md), and one touching the agent, its prompts or tools re-measures them against a real Ollama model

## UI

- one visible progress indicator per task: a panel's `RefreshButton` rings around itself; other panel work shows a `BusyBar`, and `LoadingPlaceholder` while nothing is shown yet; a spinner only on the button that started the task, the others disabled; a side panel tab whose work outlasts its panel rings its icon (`PanelTabSpec.busy`) and then nothing else in its panel spins; the ring never starts the work it shows, nor a badge the work it counts (`follow` / `followBusy`) ([surfaces.md](docs/agents/surfaces.md))
- a task changing the project's files at a click blocks the app with `BlockingTaskDialog`, confirmed inside it, cancellable between steps, its outcome telling the quality change; Git's Discard is its undo, FIDE keeping no Undo of its own ([surfaces.md](docs/agents/surfaces.md))
- a tab's badge counts only what the user can act on now, the same number on every surface; never open in a blocked state the user didn't choose ([surfaces.md](docs/agents/surfaces.md))
- a fill means "press me": only controls are filled; a tag (a status, a score, a count, a locale, a version, a Git status) is information, never clickable, so outlined (`BadgeStatus`: a 1 px border and text in its tone made readable on the surface, `AppRadius.tag`, caption size, shorter than any control, no hover fill nor pointer cursor), never in the primary color (a locale or a version is neutral), a tab icon's count (`CountBadge`) too; an action a tag would hide is a button beside it, in its row's `actions`
- never draw a popup over what the pointer is on; help on the code goes where the eyes are (the caret's light bulb and ⌘. menu), never in a side panel ([surfaces.md](docs/agents/surfaces.md))
- every row of a list or tree is a `TreeRow` (or built on one), filled while hovered; its buttons go in its `actions`, never in a `Row` beside it; a row whose name is the whole message wraps, never ellipsized; a finding in several places is a `TreeBranch.toggled` listing each ([surfaces.md](docs/agents/surfaces.md))
- every center view stays reachable from where its subject shows, never from the View menu alone ([surfaces.md](docs/agents/surfaces.md))
- facts on one line are joined by ` · ` (`AppStrings.factSeparator`), everywhere; a count goes in its widget's `count` (`SectionPanel`, `SubTabBar`, `CountBadge`), never written into a title
- build with the shared UI blocks, never a copy of one: `SubTabBar`, `RefreshButton`, `SplitPanes`, `OutlinedSurface`, `SectionPanel`, `TreeRow`, `TreeBranch`, `ChoiceButtons`, `OutputPanel`, `TaskButton`, `BlockingTaskDialog`, `PageHeader`, `AppDialog`, `EmptyLabel` / `EmptyState`, `ZoomButtons`, … ([shared-blocks.md](docs/agents/shared-blocks.md) says what each is for)
- few sizes, so the UI reads alike everywhere: pick from the scales, never add a step between two existing ones
  - text: `AppFontSize` caption 11, body 13, title 16, headline 24, display 32 (the code editor's 14 apart); one regular and one strong weight; Material's text roles map onto these (`AppTextStyle.textTheme`)
  - icons: `AppIconSize` small 12, medium 16 (the default, also for an `Icon` given no size), large 20 (the strip atop a panel)
  - controls: `AppSize.compactControl` 24 in rows, headers and toolbars, `AppSize.control` 32 standalone; every header strip `AppSize.panelHeaderHeight` 40, every row at least `AppSize.rowHeight` 28, every section or diff header band `AppSize.sectionHeaderHeight` 32, with buttons or without; measure what Material draws, as it ignores some sizes given (a `SegmentedButton`'s `minimumSize`, an icon's slot in a `TextField`)
  - alignment: the content of a box or panel starts at one edge, rows included: whatever pads content marks it (`ContentInset`), and a row in it lines its glyph up with the text beside it, only its fill reaching into the inset (`RowOutset`); never a row indented further than its heading
  - never a tab, a label or a button cut off or out of sight in a side panel at its default width: it gives way in steps instead (`SubTabBar`, `PriorityRow`)
  - spacing: `AppSpacing` on a 4 px grid (2, 4, 8, 12, 16, 24, 32); radii: `AppRadius` tiny 2 (tags), small 4 (inline code, swatches, gauges), medium 8 (every box, a button's corners while pressed), large 12 (islands, dialogs, a labeled button at rest)
  - Material 3 Expressive, as `material_ui` offers it, set in `AppTheme` alone, never per widget; the color scheme is the blue seed's vibrant variant, never its expressive one (details in [shared-blocks.md](docs/agents/shared-blocks.md))
- every text style lives in `AppTextStyle` (`lib/constants/constants.app_text_style.dart`), on the `AppFontSize` scale; never write `TextStyle(...)`, `textTheme.*`, `fontSize:`, `fontWeight:` or line heights elsewhere: pick a style there and only add a state color with `copyWith(color: …)`; a missing style is added to that file
- every color reads at WCAG 2 AA in both themes: text 4.5:1 (`AppTheme.minTextContrast`), icons 3:1 (`AppTheme.minGlyphContrast`), each new pairing added to `test/color_contrast_test.dart`
  - text and glyphs on a fill take `AppTheme.onFill(fill)`; status colors straight on a surface take `readableIn` / `AppTheme.readable`
  - dim text with `onSurfaceVariant`, never with alpha on `onSurface` or a status color: translucent text falls below AA
- every button starting the AI looks alike: `AppIcon.ai` on a `PrimaryButton` (or `SecondaryButton` beside a quick fix), its confirmation (`confirmQuickFixOver`) too, never in the error color, kept for destructive actions (`MessageBox.confirm`'s `destructive`); a pick already saying what the user wants (the language Add Locale adds) starts the task with no second question
- one glyph per verb, from `AppIcon` when several places offer it (the list in [shared-blocks.md](docs/agents/shared-blocks.md)), never a Material `Icons.*` where an `AppIcon` exists; a glyph means one verb, never two; the same action carries the same name everywhere (Copy Findings, Clean, Discard Changes / Discard All); Open in FIDE, Open in Default App and Open on a site each their own glyph; actions sharing one verb (Copy Full Path, Copy Relative Path, Copy Name) are one `MoreMenuButton` opening their menu, never a row of identical glyphs
- never the floppy disk icon (`Icons.save*`) for Save, Commit, Apply or Persist: `Icons.download`, as the editor's Save (Apple's `square.and.arrow.down`), or a plain text label
- a button's label is a short action name, a verb with its object when needed, in Title Case (`Generate Previews`, `Stage All`, `Translate`), never a sentence or a phrase telling what it applies to, how many or how (`Generate Previews for 3 more widgets`, `Translate to German`): that goes in the message above it, its row or its tooltip; a tooltip naming an action is in Title Case too (`Clear Output`)
- message bars (`MessageBox.show`) are centered at the bottom, no wider than `AppSize.messageMaxWidth`

# Area rules

Read an area's file before working on it; a rule of an area is written there, not here.

- [surfaces.md](docs/agents/surfaces.md): progress indicators and tab rings, blocking tasks, tab order, badges, the bottom panel, the editor's light bulb, the Explorer, the Test tab's Quality view, the Info tab, the overview, the title bar, center views, a finding's own fix and Copy Findings
- [shared-blocks.md](docs/agents/shared-blocks.md): the helpers, providers, test support, strings and UI blocks to reuse, the glyphs, the Material 3 Expressive setup
- [run-debug.md](docs/agents/run-debug.md): the Run & Debug tab, builds, the debugger, breakpoints, the widget inspector, the debug toolbar
- [analyses.md](docs/agents/analyses.md): analyses under evaluation (File Layout, Repeated Widget Settings, Dialogs in Views, Color contrast, Repeated Strings, Spelling, Dead parameters, Launch images)
- [quick-fixes.md](docs/agents/quick-fixes.md): which issues code fixes, refactorings across files never adding a Layers issue, widget previews
- [widget-states.md](docs/agents/widget-states.md): Split Classes, Fix States, the Widget States and Tests reaching into States checks
- [coverage.md](docs/agents/coverage.md): code coverage, its gaps and where it shows
- [packages.md](docs/agents/packages.md): the Packages tab, package health and risks, SDK constraints, lint setup, dead and inlined packages, Disk Usage
- [ai.md](docs/agents/ai.md): the AI panel, the agent and its tools, Ollama and the model menu, speed and judgment rules, benchmarks, the AI commit message

# Workflow

- after making changes, always offer a one-line git commit message covering all pending changed files; don't commit unless asked
- a commit never mentions an AI as author or co-author: no `Co-Authored-By` nor generated-with line, in pull requests too
- several features asked for together are built one at a time, each complete, checked and in its own commit before the next starts
- generated reports (`fcheck_*.svg`, `graph.*`, `layers.svg`) never go in a change's commit: `tool/check.sh` writes none, and `tool/release.sh` refreshes the README's two pictures (`fcheck_folders.svg`, `fcheck_loc.svg`) in the release commit
- when given a new rule or standing instruction, add it to this file when it holds everywhere, else to its area's file under `docs/agents/` (a new area gets a file and a line in Area rules), not only to private agent memory
