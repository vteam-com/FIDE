# Changelog

What changed in each FIDE release, newest first. `tool/release.sh` adds each release's entry: one line per commit since the release before.

## 1.10.2 - 2026-12-30

- Images: fPaint 2.5.3, editor fixes with the same file readers
- Images: fPaint 2.5.2, an editor release with the same file readers
- AI: Fix Build puts back the AI's edits when the same errors are left, unless the user asked for the change, edited the files too, or something else changed the project
- AI: Fix Build and "Fix the warnings" repaired by code first (Fix Compile Errors: imports, moved files, unfinished renames, typos), the model getting only what is left, with the agent split into one-job classes
- AI: the platform tools offered only to requests about a platform itself, never an app bundle or web links, with the rules and timings of adding and removing one
- Add|Remove Platforms
- AI: code finds before the AI does, with project_findings, file_dependencies and fix_spelling giving the local model FIDE's analyses, import graph and spelling fix, the rules saying so; url_launcher_android 6.3.36
- DRY review: one git numstat reader, ignore-comment check, per-project value, app follower, Analyzer place row and overview facts list, with shared menu and image test helpers
- Images: fPaint 2.5.1, hiding the layers of a hidden ORA group and read through its public library alone
- Images: fPaint 2.5.0, showing layers clipped to the one below in ORA, PSD and TIFF files
- Images: fPaint decodes every format it reads, opening ORA, PSD, HEIC and AVIF files in the viewer, the diff and the Info tab
- Overview: code coverage of 90% and above is all good, no longer under Worth a look, its row still telling the files not loaded or changed since
- Update Homebrew formula to v1.10.1

## 1.10.1 - 2026-12-28

- Overview: on the side panels' surface instead of the gradient; its hero tells the verdict with the tallies at its end, then the code at a glance under a divider
- Overview: on the side panels' surface instead of the gradient; its hero tells the verdict with the tallies at its end, then the code at a glance under a divider
- App Icons: icons and launch images rewritten by a fix show at once, image files and ICO frames loading again once FIDE writes assets
- Overview: a hero with the checks' progress, then the score, errors, warnings, lints and actions, and the code at a glance; every check one actionable row, in its place from the project's opening, none told twice; platforms named; section title actions at the end
- Command palette: ⌘P finds files and commands in one box (the menus', Run & Debug's and the Test tab's, only those that can start now), ⇧⌘P the commands alone; one reader of the menus' items
- One glyph per meaning (Strings, Analyzer, repeated code, call stack frames, preview scope, Open as Plain Text), and the README's panels and screenshots brought up to date

## 1.10.0 - 2026-12-28

- Shortcuts work on Windows and Linux (menus bound, Ctrl for ⌘, clashes given their own keys, keys named as the platform does); right panel tabs get shortcuts and View menu items; Clickable targets take the keyboard focus and read as buttons
- DRY review: one attachment to the app run for the debugger, widget inspector and Performance pane, one caller of Flutter's inspector extensions, one visitor of created objects, and one Git failure report and repository folder
- Widget inspector: an app stopped while the one before it is being closed no longer leaves the inspector attached to it
- Run & Debug: a Performance pane charts each frame of the app run, slow ones marked, with the widgets each rebuilt and the lines creating them, and Profile runs the app in profile mode to measure its real frame times
- Git: each change of a file's diff is staged or unstaged alone, and the editor resolves merge conflicts with Keep Ours, Keep Theirs, Keep Both or Merge Imports
- Test tab: Run Affected Tests runs only the tests reaching the files changed since the last commit, followed through imports, and every test when a change can't be followed so; commits never name an AI, and features asked for together are committed one at a time
- DRY review: one check for the lines a node spans, one library of a part file, one Layers check before writing, one gutter marks class and one rewrite to an existing widget or helper; shared test clipboard, diagnostics, metrics and Git remote
- Coverage: widget previews no longer count, as only a previewer runs them; a line missed at an annotation belongs to the declaration under it, not to the file or class
- Write Test: code alone tests copyWith, constructors, constant getters and plain assignments, 14 fPaint gaps in 113 s instead of the AI's 524; needless imports dropped without dart fix; the AI form tried and turned down noted
- Write Test: finds a file's tests wherever the project keeps them, covers the lines it can instead of all or none, and shows the AI how the project calls the code and fakes its plugins; lint fixes repeat until clean, cut replies ask for one short test
- Write Test: tests are lint-clean, close a short file's related gaps together and must notice changes to the code they run; the AI gets re-exported types and example tests, and says first when no test can run the lines
- Write Test: code finds the gap's context, the local AI writes only the test, kept once it compiles, passes and is measured to run the lines; lines for other systems are told at once; AI panel coverage requests take the same path
- Coverage view: Files is a pane of its own filling the panel to its bottom (SplitPanes), no longer capped at 400 px, its rows built lazily
- App Icons: iOS launch images still Flutter's placeholder are a problem, as flutter build ipa tells it (LaunchImageChecker), shown in the iOS card and replaced from the master by Fix, icons that are right kept
- Update Homebrew formula to v1.9.5

## 1.9.5 - 2026-12-25

- CI runs dart analyze and fCheck strict; check.sh always runs the layers check (fide_layers_test: analyzer on, no file skipping it, no violation); generated SVGs untracked, README pictures refreshed only by release.sh (tool/fcheck.sh shared runner)
- DRY review: one FixAction for every fix button, shared package/pub helpers (PubSdk, version moves, pub cache, overrides), one wording per message (exit codes, Layers refusals, counted nouns, percent), Ollama failures worded once, LspSeverity, Clickable, shared test helpers; shared-blocks.md lists them
- DRY review: one FixAction for every fix button, shared package/pub helpers (PubSdk, version moves, pub cache, overrides), one wording per message (exit codes, Layers refusals, counted nouns, percent), Ollama failures worded once, LspSeverity, Clickable, shared test helpers; shared-blocks.md lists them
- Spelling: a word's wand is now the editor's Rename, filled with the word itself and proposing no name; SpellingSuggester removed, so the check no longer looks for a nearest word on every finding
- Labeled task buttons keep their label while running, the red Stop in their icon's place; the title bar names what its debug toolbar targets (macOS · Debug, Chrome for the web), opening the Run & Debug tab at a click and hiding before the project's name narrows
- Update Homebrew formula to v1.9.4

## 1.9.4 - 2026-12-24

- target latest flutter/dart
- Remove Dead Code also clears the dead code dart analyze reports and dart fix leaves (unused_element, unused_field, unused_local_variable, unused_label, dead_code), read by UnusedCodeFinder from the kept resolution's own diagnostics, writes and initializers included, so the Dart analyzer issue offers code, never the AI, for it
- Upgrade and Override move every package the new version needs with it (PackageCascade, read offline with the holds into PackageResolution), the review listing the pins it raises before the click, all in one pub get
- Packages tab tells who holds each newer version back (overrides, the Flutter SDK, other packages, an old SDK, a dependency of the latest, the pubspec's own pin), read offline (PackageHolds), in an open Held Back box, and offers Override, which forces the latest in the dependency_overrides pub reads (pubspec_overrides.yaml when it has some), rolled back when pub fails; pub conflicts summarized by their reasoning
- Packages tab rings until the dead packages are found, as its badge counts them and their analysis waits behind the quality's
- Remove Dead Packages no longer fails with "object is unsendable": the dead packages are found in a static helper, so the isolate's closure doesn't carry the notifier
- Packages tab badge counts dead packages too, each once, as they are packages to act on (PackageLists.actionable)
- Build failures read by code: BuildFailure drops the tool's noise and finds causes no edit fixes (Xcode account, outdated signing profile, stale pod specs), offering Open in Xcode / Update Signing / Update Pods in place of the AI; build errors include stdout's error entries, as xcodebuild prints there; Fix Build gets the cleaned errors and where they lie, and changes nothing for causes outside the project (fixBuildOutside 1/5 → 4/5)
- Apply Dart Fixes finishes what dart fix leaves half done and never leaves the build worse (AnalyzerFixer: pins packages added as any, ImportMigrations moves skipped files off deprecated libraries, DeprecatedImportHider hides ambiguous deprecated names, tidy pass, dart analyze check with rollback); fCards material_ui migration 91 → 0 findings, no AI
- dart analyze section badges its diagnostics and offers Fix, opening the How to Fix of its most serious issue as the overview does (OutputPanel count, OutputFix code fixes)
- Badges reflect the project from the start: badgeSourcesProvider starts every badge's work once the user pauses (IdleGate, UserActivityListener); the Test tab badges its quality issues (qualityIssueCountProvider)
- DRY review: one canvas viewport for every graph view, CompactIconButton.close, BlockingTaskDialog.stop, AppIcons for repeated glyphs, relativeOf/shownIn/Generations/jsonObjectOf/SvgSize/isOnPath replace copies, shared test temp dirs, containers, pumps and fakes; shared-blocks.md updated
- AGENTS.md: keep the rules that hold everywhere (100k → 17k chars) and move each area's full rules word for word to docs/agents/\<area>.md, indexed under Area rules; record that FIDE's AI stays local-only
- fix CICD upgrade Flutter 3.50.4
- Suggested commit message: Add Linux Homebrew install, and update the formula on each release

## 1.9.3 - 2026-12-21

- fcheck.env 1.7.0
- Use fcheck 1.7.0, which exports the package dependency graph the Package Dependencies view reads, fixing CI's build against pub.dev
- Ollama starts only when AI is asked for, and when FIDE is opened from Finder: the setup check asks its server over HTTP instead of running ollama list, which opens the Ollama app on macOS; ProcessRunner finds bare commands on the login shell's PATH (ExecutablePath.resolve); AGENTS.md updated

## 1.9.2 - 2026-12-21

- Architecture: a file picked in the graph shows its layer, findings and imports in the Info tab (ArchitectureInfoSection, architectureSelectionProvider) instead of a pane beside the graph; picking a related file there glides the graph to it; AGENTS.md updated
- Architecture graph reachable again (Show Architecture on the Layers issue, the Explorer's Layers sub tab and At a glance's layers), and a Package Dependencies view of fCheck's package graph opened from the Packages tab (CenterViewButton); AGENTS.md updated
- DRY review: one task-button widget, one name and glyph per action, shared widgets and helpers replace copies, UI text in AppStrings split by area, shared test helpers and fakes; AGENTS.md updated

## 1.9.1 - 2026-12-21

- UX: overview verdict counts things worth a look by tone instead of score bars (no 100% under Needs attention); rows end in a chevron opening their review, the name in its tone with details dimmed, a measure's score as a tag; At a glance as stats; ScoreGauge removed; AGENTS.md updated
- FIDE's dead-package check now gives the same answer as the other session's review on all four anapay packages, and the Packages tab has a Copy button for sharing its findings.
- AI: rename_symbol renames a declaration and its uses in one step through the resolved analysis; a plain "rename A to B" request is done by code with no model round (rename benchmark 4 steps ~6 s → 1 step ~3 s); DeclarationFinder.single shared with find_references; AGENTS.md updated
- UX: Run & Debug opens on a platform the project runs, unsaved; the Analyzer and Strings badges count only what the user can act on, as the overview does, findings with no change offered folded last; the verdict card stacks and issue rows wrap when narrow (TreeRow.wraps); Disk Usage scrolls within its pane instead of overflowing; AGENTS.md updated
- Integration tests: main test follows the current UI (AppCommand label, wizard step 3, no loading screen, Folders sub tab, Tests view, waits for the editor, settleFor shared in steps.dart); AI test starts Ollama but never installs it, skipping when missing, test_ai.sh runs it; screenshots test skips without FIDE_ROOT; Ollama's cloud models left out of the local catalog, which failed the setup check as "not installed"
- Tests: coverage 82.1% → 85.1% (ARB migration, string lookups and localizer, package inliner, coverage fixes, dart fix, verdict builder, dead parameter folds and values, five untested widgets); fix ARB migration undo leaving new locale ARBs and dead parameter values in string interpolation losing their import

## 1.9.0 - 2026-12-20

- Packages tab: Disk Usage pane, the project by top folder with Clean on build output, the shared Flutter SDK, Dart SDK, pub cache (Remove Unused via dart pub cache gc) and analysis cache; Add Lint Rules health check and quick fix; FileAction.onDiskMenu and AppIcon.clean shared; AGENTS.md updated
- Packages tab: Disk Usage pane, the project by top folder with Clean on build output, the shared Flutter SDK, Dart SDK, pub cache (Remove Unused via dart pub cache gc) and analysis cache; Add Lint Rules health check and quick fix; FileAction.onDiskMenu and AppIcon.clean shared; AGENTS.md updated
- DRY: one VM refusal guard (vmGuarded), ValueRow for variables and widget properties, TreeRow.blankIcon, showRunTabOn, openLocation
- Widget inspector in Run & Debug: Widgets and Widget Details panes; tap a widget in the app to open its line, the caret on a line picks its widget in the app, quality issues on each widget, refreshed after hot reload, restart or route change; StatusTone.mostSerious and lazyRowCentered shared; AGENTS.md updated
- Git tab: run Git from the repository's top folder, so a project opened in a subfolder of its repository stages, unstages, discards and opens its changed files
- Make Number Constants: magic numbers named by code as typed, file-private constants instead of the AI; Apply Dart Fixes reads fixable codes from dart fix --dry-run; AGENTS.md updated; fCheck graphs regenerated
- Material 3 Expressive and current M3 look: buttons morph when pressed; title bar Play as a filled circle, crossed out when the run can't start; one loading indicator for every loading page; wizard steps and running tasks in the scalloped shape; progress and sliders in the current M3 style; one menu shape; vibrant color scheme, light glow lowered to keep dim text at AA; M3 spring for the graph glide; instant splitter grip; message bar on AnimatedOpacity; audio saves write beside the file and move over it; Analyzer badge no longer crashes once Dialogs in Views ran; AGENTS.md updated; fCheck graphs regenerated
- Material 3 Expressive and current M3 look: buttons morph when pressed; title bar Play as a filled circle, crossed out when the run can't start; one loading indicator for every loading page; wizard steps and running tasks in the scalloped shape; progress and sliders in the current M3 style; one menu shape for the menu bar and popups; M3 spring for the graph glide; instant splitter grip; message bar on AnimatedOpacity; audio saves write beside the file and move over it; AGENTS.md updated; fCheck graphs regenerated
- Material 3 Expressive look: buttons morph when pressed; title bar Play as a filled circle, crossed out when the run can't start; one loading indicator for every loading page; wizard steps and running tasks in the scalloped shape; progress in the current M3 style; M3 spring for the graph glide; instant splitter grip; message bar on AnimatedOpacity; audio saves write beside the file and move over it; AGENTS.md updated; fCheck graphs regenerated
- Material 3 Expressive look: buttons morph when pressed, progress in the current M3 style with gauge stops in their tone, morphing loading indicator while a project loads (InlineSpinner removed), one turning scalloped shape behind running tasks, M3 spring for the graph glide, instant splitter grip, message bar on AnimatedOpacity; audio saves write beside the file and move over it; AGENTS.md updated; fCheck graphs regenerated
- Motion: splitter grip shows instantly, message bar fades with AnimatedOpacity, architecture graph glides on the M3 standard spring; prototype M3 Expressive loading indicator (one turning scalloped shape) behind running tasks; audio saves write beside the file and move over it, so no reader sees half a sound; fCheck graphs regenerated
- DRY review: Run menu hot reload follows the platform shown; one isMemberName, relativeFileOfUri, returnedBy, publicNameOf, SourceLocation ordering, test-path check and Generations; folder, file and command names as constants; ButtonWrap and FactsLabel; glyphs, Callers and Copy labels made consistent
- Performance and DRY review: localization reloads only on changed string issues; project measure kept per project and walked off the UI isolate; stat walks, Git moves and untracked counts no longer repeat or block; worker analyses read lib from the kept resolution; collapsed branches and copy text built lazily; one yamlMapOf (malformed cspell.yaml no longer fails Spelling), percentOf, QuickFixButton and ReadableError for raw errors; view glyphs from their enums
- Performance: analyses share one queue, wait while a task writes, reuse one kept resolution and the language server's diagnostics; quality values compare by value and are indexed per file; tab badges, outline, console, AI panel and splitters stop rebuilding what didn't change; long lists lazy; Fix Word, Remove Dead Code, reply links and other project-wide work moved off the UI isolate

## 1.8.5 - 2026-12-15

- Fix four bugs from the SOLID review: the Run menu and debug toolbar command the platform shown when used; the Packages badge, card, lists and overview count one PackageLists; leaving an audio file saves its edit; an unknown fCheck analyzer gets no Fix with AI by default
- Run & Debug by platform: the platform picker heads the tab and everything below it is that platform's (Clean, Build, Run and Debug as labeled task buttons with a one-sentence warning when it can't build, its newest app built with its own path, size and a path menu, Call Stack, Variables, Watch, Breakpoints); each platform runs and debugs its own app under its own action ids and debugger, a pause showing its platform, the title bar, Run menu and editor following the platform shown; Launch/Debug sub tabs, the action rows' hot reload controls, the Build Info box and the app icon removed
- Run & Debug by platform: the platform picker heads the tab and everything below it is that platform's (Clean, Build, Run and Debug as labeled task buttons with a warning when it can't build, its last build as plain rows with Reveal in Finder, Call Stack, Variables, Watch, Breakpoints); each platform runs and debugs its own app under its own action ids and debugger, a pause showing its platform, the title bar, Run menu and editor following the platform shown; Launch/Debug sub tabs, the action rows' hot reload controls, the Build Info box and the app icon removed
- Debug toolbar centered between the project and the panel buttons; Play starts debugging when nothing is debugged (Run & Debug's Launch view, Run Debug, output shown), green when ready, orange with the reason in its tooltip (platform missing or unbuildable, last build failed, dart analyze errors); title bar status glyphs readable on the workspace gradient
- Rename LoadingIndicator to LoadingPlaceholder, as material_ui 1.14.0 exports a LoadingIndicator of its own
- Left panel follows the work (Explorer · Search · Git · Packages · Test · Run & Debug), Organized becomes an Explorer sub tab, every tab has a shortcut; debugger on the VM service: gutter breakpoints, paused line, Debug view (Call Stack, Variables, Watch, Breakpoints), title bar toolbar at the left above the Debug view and Run menu commands; build and run output moves to the bottom panel beside the terminal
- DRY: the overview names locales through LanguageCatalog.badgeOf; Split Classes' row button takes its QuickFixIcon glyph; the Run tab's app icon Review is the overview's (reviewOverviewMeasure)
- Tags are outlined with 2 px corners and even padding (BadgeStatus, AppRadius.tag, AppTextStyle.tag), never filled nor clickable, tab icon counts lowered off the strip's edge; actions hidden in counters become buttons beside them

## 1.8.4 - 2026-12-14

- Language server: edits made while CodeForge 12.3.2 opens a file reach the server once open (DartLanguageServer.resyncOnceOpen); its test gets a timeout above its 60 s wait
- Rename and Go to Definition work on a declaration's own name; the terminal no longer crashes resizing once its scrollback filled up (ReflowSafeTerminal works around xterm 4.0.0's reflow)
- Rename and Go to Definition work with the caret on a declaration's own name (NameLocator reads the name a declaration declares)
- Fix one finding at a time (QualityFinding.fix; Remove Parameter per dead parameter); Info tab lists the caret line's issues with their fixes; the light bulb takes the line's issue tone and leads its menu with their fixes
- Dead parameters: parameters every call gives one value found on resolved code (test seams kept, public API and hidden calls skipped), Remove Dead Parameters inlines and folds the value and drops the arguments, Layers-checked; Repeated Widget Settings leaves project widgets to it; issue dialogs offer Copy List (QualityIssue.shareText) to share findings and fixes
- 1) AI - Better Generated Commit Comment
- Empty labels centered in their container; a box inside another insets tighter (AppPadding.nestedBox via SurfaceNesting) so nested boxes show more content
- Fix outcomes tell what the task did for the quality score; large files count only those a clone carries, each shown with its path and size; Git Discard stays the undo; check.sh reports failures only
- Fix outcomes tell what the task did for the quality score (Quality 82% → 87%), once its saves are analyzed again; Git Discard stays the undo; check.sh reports failures only
- SOLID review: services return data and AgentReports words it for the model; one AgentSkills table offers each topic tool; AgentInsights with project-relative paths; PersistedNotifier.initialValue; OutputFix; CodeDeclarations.innermostAt
- AI: find_references, diagnostics, git_changes and run_tests tools offered by topic; Ask AI quotes the code at the caret; Fix Errors on test and app errors; default model by memory; search leads with files named after it
- AI: project_declarations ranks every declaration, answering questions about the code as a whole; code spans in replies open the file or declaration they name
- AI: outline_file lists a Dart file's declarations with their lines; find_declaration, for edits only, tells where a name is declared
- Diff view: Discard Change on each change, undoable in the editor; undo history kept by the session and cleared when another file loads
- Improve UX of Spell checker
- update package  file_picker: 13.6.2
- Overview: verdict, Worth a look, All good and At a glance instead of the card grid; Info: Recent Files; Spelling: Ignore in Code, accented words read whole, other languages' words and PEM keys left unchecked, score of the app's words, App and Tests boxes, filter applied as typed
- update packages

## 1.8.3 - 2026-12-12

- Inline: copy the libraries of parts and the barrels between copied files, rewrite part of to the library's path, judge Layers on lib only, head split files with the license notice, keep a done inline from failing on a split, remove emptied folders on rollback; Explorer: drop target fills only for a drop; package_usage tool reads package: URIs; move and inline text in AppStrings
- Packages: usage per package (review and AI package_usage tool) and Inline into lib/third_party for small weak permissive packages; Explorer: drag and drop moves files and folders, imports following moved Dart files; empty AI answers asked once more
- Refactor third party packages
- Color contrast: Fix Contrast quick fix (on-color of the scheme role drawn on, black or white on a fixed fill, consts dropped, written through SourceWriter) replaces Fix with AI where code can tell the color; CustomPainter canvas text no longer judged against the surface
- Dart analyzer: Remove Unused Imports quick fix (dart fix for unused_import, unnecessary_import, duplicate_import) replaces Fix with AI on import findings
- Recent projects: keep up to 20 (welcome list scrolls in a SectionList); project menu shows each project's version and last change under its name (RecentProjectLabel, recentProjectFactsProvider, ProjectFileWalker.lastModified) and drops Go to File (AppCommand.inProjectMenu); title bar shows the version as text after the name, ProjectVersionBadge removed
- DRY review: shared AiButton, ActionCard.finding, OpenInFideButton, CenterPageHeader, DropdownMenuButton.choice, TitledGroup, LocaleBadge; ProjectScoped panels; one glyph per verb; Dart syntax-tree helpers, CodeTaxonomy names, FileExtension-only extensions; ActionGuard, whenSavesPause, isolatedAnalysisProvider, LineColumn/SourceLocation; string fixes write through SourceWriter; GitStatus stale lookup fixed
- Title bar shows the project version (ProjectVersionBadge) after its name; Info tab drops the ProjectHeader; a file's copies share one Copy menu (MoreMenuButton icon/tooltip, FileAction.menuItem shared with the project trees' menu)
- Test tab: Quality sub tab (QualityView: ProjectQualityCard, dart analyze output) as the one place verifying quality, ringing the Test tab; Info tab keeps only the selection; title-bar score opens Test › Quality
- ChoiceButtons: picked segment filled in primary with onFill glyph, 16 px glyphs, theme-colored borders; isAvailable shows available values in green and others dimmed (PlatformSelector: configured platforms green)
- Workspace: outline the active panel in the accent color, fading as focus moves; split side panels trace it around each pane (PanelSurfaceOutline, joinsAbove/joinsBelow) so it never crosses a gap
- Theme: stronger workspace gradient edge so panel gaps read, section headers on a tinted panel step (AppTheme.headerFill) instead of a gray matching the gradient, contrast test for the header band
- Code review: Remove Dead Code keeps a suppression's reason and drops line-level fCheck codes with their declaration (IgnoreComment, DeadDeclarationCut split out of DeadCodeRemover), caret kept on the last line when a move drops lines, unreadable files in the editor session, string review rows on LocationRow
- Code review: Add Types resolves self-imports against the file's own package, Remove Dead Code keeps code sharing a line, late project values dropped, preview frames indented as their row, dropped jobs always answered, string review rows on LocationRow, PanelScrollView.builder inDialog without its own inset
- DRY: blocking tasks and quick fixes show their outcome in their dialog (runToOutcome, QuickFixReporter), one Split Classes write path, one rename prompt, counts in SectionTitle, outline BusyBar, plurals through LocaleNumber.count, failures through ReadableError.failed, reveal/copy/search/accept glyphs from their tabs and AppIcon, HoverFill row fill, ActionList on TreeBranch, ContainerCounter.pending, Commit as a TaskButton, ReviewButton and CenterView.icon, DiffSidesBox, ToolStatusRow, Format File in the Edit menu, Generations, TextEdit.wholeLines, ImportScope.unusedAfter, one package: URI resolver, FileSnapshot, StatelessWidgetCode, ProjectPersistedNotifier, followAnyLoading, SdkFloor from Pubspec, CodeTaxonomy/ProjectPaths names, FileExtension registry, meaningful AppStrings names, sizes on the scales; AGENTS.md: dart analyze always clean, DRY shared blocks
- Code review: commit message kept when a commit fails, preferences never retried and narrow logged catches, UI text in AppStrings, BlockingTaskDialog in lib/dialogs, string fix counts in tooltips, follow's lifetime contract documented, PreviewController split (SupersedingJobs, PreviewViewport, PreviewSources)
- Code smells: one OpenProject state with project-switch resets, badges/rings via follow, kept Git draft, task ids for chat/previews, AiRequestRouter and typed agent messages, WidgetKinds/CodeTaxonomy/TextEdit/SourceLocation/SearchOptions, GitService split, AST rewrites instead of regex, narrow logged catches, BlockingTaskDialog outcomes for Strings and app icon tasks, TreeDepth, LineDiff, RunActions, AudioEditController, lib/dialogs, DataKeys, Riverpod off the legacy API; AGENTS.md rules for them

## 1.8.2 - 2026-12-11

- SplitPanes: every splitter between two open panes drags, taking room from the nearest panes beyond it; dragged panes keep their height as dragged; one layout path and one sum
- DRY UI: zoom buttons on every canvas (CanvasController), recent projects as TreeRows, Coverage branches via TreeBranch.toggled, wizard and Settings on shared blocks, string review rows as LocationRows, one meaning per icon, Title Case action tooltips, HeaderBar.toolbar, flat Info and localization rows
- DRY UI: PageHeader for every page and screen, AppDialog for every dialog, ActionCard as a SectionPanel, SectionList, IssueRow on TreeRow; one glyph per action (AppIcon delete/clear/lightBulb, distinct Open icons, AI icon on Translate); localization steps named, single Refresh; NoProjectPlaceholder on center pages; Run tab shows platform status once
- Diff: lines too wide for their side scroll sideways together, Wrap Lines toggle wraps them in taller rows (jumps and minimap follow the row heights); output console's Wrap uses the same toggle
- Packages: health per package scored out of 100, weak packages lower the quality score, leaner panel, card sets pubspec.yaml's SDKs apart from its packages'; SDK constraint check against pubspec.lock with Raise SDK Constraint; Git tab dots commits waiting to be pushed; PubDev shared by changelog and health; imports sorted
- Packages: health per package (last release, required Dart/Flutter, pub points, likes, downloads) scored out of 100, green check at full score, weak packages lower the quality score; leaner panel titled Packages, described by the card's lines, Upgrade All only while one can be; PubDev shared by changelog and health; imports sorted
- Packages: health per package (last release, required Dart/Flutter, pub points) scored out of 100 on every row and in its review, weak packages lower the quality score; PubDev shared by changelog and health; imports sorted
- DRY: shared GitFileRow for working-copy and commit files, OpenOnSiteButton for pub.dev and the Git remote, Set.toggle for every open/close list; commit rows show the expansion chevron
- Git: Recent Commits open on select, showing author, date, full hash, the files changed with their line counts, and Open on GitHub/GitLab/Bitbucket
- Git: Recent Commits name who made each commit, their initials in place of the unchanging commit glyph, age before hash, full details on hover
- Git: Pull before Push, each named beside its icon; Editor: active file listened from the open documents, fixing "rebuilt multiple times in the same frame" when opening a project
- Title bar: quality score always beside the project name, light bulb before it while something needs fixing
- Changelog: drop earlier drafts of features committed several times (SOLID, Packages, AI Tools, Architecture layers, Previews, Repeated Strings, Localization panel)

## 1.8.1 - 2026-12-10

- Git: merge conflicts parsed by XY pair into a Conflicts pane (stage to resolve), commits refused while one remains, copies shown as copied; DI: I/O services required and served by providers (login shell environment, ProjectFileWalker); EditorScreen split into focused collaborators (881 → 465 lines), caret coverage action tested per gap kind
- SOLID: fixes write through ProjectEditor (unsaved edits kept), one per-kind coverage action, workflows moved from widgets to controllers (Split, Share Strings, Search with Replace All blocking), static services and caches injected, narrow interfaces (ReferenceFinder, EditorCommands, SoundPlayer), lazy quick-fix metrics, GitFileStatus enum, big classes split (ClassSplitter planner, Extract Dialog, Repeated Settings, CommitDigest, PreviewController, AiChatNotifier, OllamaClient)
- Colors: status tones from one source (AppColor via StatusToneStyle), popups outlined in the one line color, OutputSeverity.tone, no translucent text (platform icons, syntax variables), running actions in the selected fill, unused AppOpacity/AppShade steps dropped
- DRY: Git panes built from one title each (_sectionPane, _buildFilePane), no dead isExpanded on pane sections; SplitPanes shares and loose layout in one place each (_sharesOf, _layoutUpTo)
- Side panels: SplitPanes, each section a pane of its own (Git: Staged Changes, Changes, Untracked, Recent Commits; Strings: Locales, Unlocalized Strings, Repeated Strings, Keys), its SectionPanel heading it without a box, folding it when collapsed, short panes taking their height and open ones sharing the rest; SectionHeader shared by boxes and panes
- Side panels: VerticalSplit, two panes split by the editor/terminal splitter, its gap showing the workspace gradient as between islands (PanelSurface, PanelSurfaceGap, one island corner radius) and its height kept; Git tab splits its changes above its recent commits, Strings tab its localization sections above its keys
- flutter-version: '3.50.2'

## 1.8.0 - 2026-12-09

- DRY: SemanticVersion.tryParse shared by changelog, pub outdated and releases; one hand-written Dart check (ParsedSourceFile.isHandWrittenDart) for analyzers, search ranking and Repeated Widget Settings; ProjectMetrics.isHostedPackage; one .dart constant; one fake project search for tests
- AI: questions with pasted code or asking verbs stay questions; search ranks source folders before the search limit and survives unreadable files; list_files stops at its limit; empty replies retried thinking only on edit steps; package review guards non-semver versions and non-hosted packages
- Packages: a left-panel tab between Organized and Git, headed by the overview's Packages card and badged with the packages to review: updates checked when a project opens, each opening its changelog since the current version (pub cache or pub.dev archive) and upgraded alone, pubspec.yaml restored when pub get fails; newer versions that may not be mutually compatible listed apart in orange; discontinued, retracted or advised packages lower the quality score as Risky packages; Run tab's Packages section removed

## 1.7.3 - 2026-12-08

- update packages fcheck, file_picker, material_ui
- Analyzer: Extract Dialog moves a view's dialog into its own widget in lib/dialogs, passing what it reads from the view and checked to compile; Analyzer fixes are checked to compile (ReferenceFinder); Split Classes' import lookup shared as ImportScope
- Analyzer: Dialogs in Views review lists the dialogs a view builds itself (ViewDialogAnalyzer), replacing the Organized tab's orange showDialog warning; Reveal in FIDE Analyzer opens the review listing a file on its first finding
- Localization: adding a locale translates it at once, the pick being the confirmation; AI quick fix confirmations carry the AI icon and are no longer drawn as destructive; translation summary counts texts the same in both languages as translated and pluralizes files
- Translate: plural and select messages are sent to the model as their case texts only (IcuMessage), FIDE keeping their structure, and a translation adding a brace is skipped, so gen-l10n no longer fails on a translated "other
- AI: any AI action starts a stopped Ollama itself (OllamaInstaller.startIfStopped) and uses the model picked, so the commit message and other AI buttons work without opening the AI panel first
- Quick fixes: Add Types clears always_specify_types with dart fix (DartFixer), dropping the self-imports and prefix0 prefixes it adds, so the Dart analyzer issue needs no AI for them
- Output: one console per run, errors and warnings colored in the order they came, Errors and Warnings filters keeping each entry's lines (OutputEntries), a failed run opening on its errors, Show in Context going back to every line
- Review fixes: a run timed while saved durations load keeps them, timings kept per platform log, ⌘⌫/⌘⌦ leave a read-only editor alone, output stays left to right in RTL locales
- Actions: Clean, Build, Run and the test runs show their running time and the time left, from the last successful run's time kept per project and platform (ActionTime, TaskDurationsNotifier); app runs are timed to their launch
- Output: links start where a path does and are found per line, the log is laid out in blocks of lines so an update re-lays out only the blocks it changed (58 → 7 ms per update on a full test log), a selection across blocks copies line by line (LineBlocksSelectionDelegate)
- Tabs: CountBadge sits past the icon's top end corner instead of over it, counts above 99 read 99+ (AppMetric.badgeMaxCount)
- Diff: tint deleted and added lines from the readable red and green so they show in the dark theme, hatch the side missing the line, mark −/+ after the line number; code in the text color, AA-checked on the tints
- Dart analyzer: Sort Dependencies fixes sort_pub_dependencies with fCheck 1.6.8's PubspecDependencySorter on every pubspec.yaml; QuickFix.dartCodes lets lint fixes join the Dart analyzer issue
- Editor: macOS keys: ⌘←/⌘→ line start and end, ⌘↑/⌘↓ top and bottom of file (⇧ selects), ⌘⌫/⌘⌦ delete to line start and end, ⌥↑/⌥↓ move line (EditorShortcuts)

## 1.7.2 - 2026-12-05

- CI: stop tracking pubspec_overrides.yaml, whose local ../fcheck override broke the v1.7.0 and v1.7.1 release builds
- Coverage: Run All Tests measures every lib file; the Test tab's Coverage view lists the Path to 100% (Remove Dead Code, Ignore in Coverage, Write Widget Tests, AI Write Test) and the files left, most covered first; the editor marks lines never run; drop unused PanelHeader; code_forge 12.1.0
- AI: the model menu lists Ollama's downloaded models, the one in use checked on top, then the recommended ones, Search Models… and Download Model… for any other
- AI: list every tool FIDE offers the local model from a Tools toggle below the prompt or a / command
- Preview: a part file shows its library's previews under a row opening the library, instead of asking to select it
- Search: tell apart nothing searched, a failed search (with Refresh) and no matches (naming the query and the toggles narrowing it)

## 1.7.1 - 2026-12-04

- fcheck 1.6.7

## 1.7.0 - 2026-12-04

- DRY: one box corner (AppRadius.box, AppTheme.boxShape) for every box, field, menu and list tile; OutlineKindIcon shared by the outline and completions; TruncatedText in the architecture toolbar and completions; color swatches back to the small corner
- UX: one size scale for the app (text 11/13/16/24/32, icons 12/16/20, controls 24/32, 40 px headers, 28 px rows, 4 px spacing grid, radii 4/8/12), Material's text, buttons, menus and dialogs themed onto it, roomier panels and a larger default window
- Explorer: the Layers view glides to each file opened in the editor, through ArchitectureViewport (zoom, pan, fit and reveal) shared with the Architecture view; architecture_canvas formatted
- DRY: sub tab views share SubTabView (SubTabBar reads their icon and label), ArchitectureCanvas.fitScale and ArchitectureFocus.reused shared by the Architecture view and the Explorer's Layers
- Explorer: Folders and Layers sub tabs, Layers showing fCheck's folder layers on the Architecture canvas, opened down to the open file, elbows by default; folder arrangement, hover and edge style buttons shared with the Architecture view
- Architecture: the folder layers keep room on the right for a hovered file's edges, laid out with the folders, so the canvas no longer clips their lanes
- Architecture: folder layers view from fCheck's folderLayersOf: folders nested and ranked as fCheck does, collapsed by default and opened by tapping their header (and by Find File or a selection inside), folder dependencies on the left and imports on the right, each along its own non-overlapping 2 px lane, as elbows (fCheck's) or curves, thin at rest, hovering a file or folder showing its edges alone, upward ones and folder cycles flagged; the arrangement is a one-of-three pick
- Previews: the host app gives the project's localizations to the dialogs and sheets previews open; generated previews pass a private named parameter (this._name) by its public name
- Previews: a preview laid out empty says it renders nothing instead of "Not rendered yet"; the registry hides the previewed file's own names from its imports, so two files' previewScopes no longer clash
- Quality: Remove Dead Code deletes the files nothing reaches (with the tests testing only them) and removes unused declarations, variables and the imports only they used, checked to compile, instead of offering Fix with AI; AGENTS: always prefer deterministic code to the AI
- Previews: a successful reload no longer reports "The app is not running"; generated previews provide the scopes the app provides (the project's inherited widgets as its code builds them, those passing down objects built without arguments) through a wrapper, for widgets whose imports reach them; sample a widget argument as a Text naming it, not a 400-pixel Placeholder overflowing rows and tiles
- Spelling: accepted words live in cSpell's word list, shared with VS Code (cspell.json, else .vscode/settings.json cSpell.words, edited in place), with Accept All and Open Word List; Dart's keywords are known words; skip generated files and names the project calls into but doesn't declare; each word opens into its places; App: list and tree rows fill on hover, their buttons inside the row
- Spelling: skip Dart files whose header says they are generated and not to be edited, as ParsedSourceFile.isGenerated now reads it Spelling: skip generated files and the names the project calls into but doesn't declare (ExternalNames), which Fix Word leaves alone; each word opens into its places; App: list and tree rows fill on hover, their buttons inside the row (TreeRow.actions)
- Deps: fCheck 1.6.6, skipping hardcoded strings and magic numbers in @Preview code;
- App: while a project loads, the overview shows its header named after its folder, with its known app icon, and the side panels show its name over a spinner
- Strings: split the tab into Localization and Spelling sub tabs and spell-check the English template ARB; list ARB keys sharing an English text under Repeated Strings instead of a separate banner, each key opening at its line; give Unlocalized Strings an icon and count
- App: rename the Localize tab to Strings and move Spelling into it, its word list capped; add Accept Word to the caret's ⌘. menu for a word the Spelling check flags, sharing the Strings tab's action; rename the Strings section to Unlocalized Strings
- Localization: add Repeated Strings, hardcoded values written in several places, each a collapsed branch, with Share Strings naming each once in DataKeys or AppStrings, part files included through their library's import; hide the Strings section's "every string is localized" when the project doesn't localize; share FIDE's own repeated strings
- App: add a Repeated Strings panel to the Localization tab, listing the project's hardcoded strings written in several places and offering Share Strings to name each one once as a constant; StringConstantsExtractor now rewrites data ids and text into ConstantsClass.dataKeys or ConstantsClass.appStrings in one pass, with tests grouping values across files and keeping only data ids for localized projects

## 1.6.0 - 2026-12-01

- App: run flutter in a shell from ProcessRunner alone; the no-project placeholder says the project is loading without a busy bar, the overview alone showing its first analysis
- App: drop the loading project screen; opening a project shows the IDE at once, the overview showing the project's icon and name over a busy bar until its analysis arrives
- AI agent: split CodeEditAgent into file tools, skill catalog, context budget and reply checks, with each kind of task stated once as an AgentTask; AiChatNotifier.send routes through _respond and _runAgent
- README: add a Screens gallery of the main views (overview, editor, Analyzer, Run, Git, AI) and a contents line, and bring the Analyzer section up to date; the screenshot test also captures the Analyzer and Run panels
- Analyzer: copy findings as Markdown; Repeated Widget Settings rewrites repeated widgets as calls to the project's own helper functions in one click, keeps theme advice to themed widgets, and no longer reports named constants or different styles as drift

## 1.5.5 - 2026-12-01

- Diff: show a line edited in place as one modified row, highlighting only the characters changed on each side
- Editor: replace CodeForge's hover card, which covered the line pointed at, with a light bulb centered on the caret line in a strip before the code (⌘. / Edit > Show Actions), opening Go to Definition, Rename (from any use, across files), Search in Files, and Reveal in Finder, FIDE Explorer and the new Reveal in FIDE Organized
- Git panel: tapping a changed file opens it on its diff view, replacing each row's diff button, the diff showing once the editor loads that file instead of after a fixed delay
- Diff: open on the first change instead of the top, and count changes in view as reached once scrolled to the bottom
- Dialogs: size the issue details, blocking task and string review dialogs to the window (600–1000), and move the editor styles into CodeForgeStyling for code_forge 12.0.0

## 1.5.4 - 2026-11-25

- improve terminal default input cursor when opened.
- macOS: raise the open-files soft limit at launch, so flutter test --coverage from FIDE's Terminal, Run and Test no longer hangs on "Too many open files"
- update pubspec
- Add support section to README
- Add funding information to FUNDING.yml

## 1.5.3 - 2026-11-25

- Status and Info: every card is a collapsible SectionPanel — StatCard built on it, SectionPanel takes an icon before its title, Spelling gets one
- Quick fixes: the issue dialog morphs into the fix, ticking off each finding as its file is fixed, the outcome shown in place; message bars centered at most 600 px wide
- Widget States: read the check from fCheck 1.6.5 (widget_state, ProjectMetrics.widgetStateIssues), dropping FIDE's own analyzer

## 1.5.2 - 2026-11-24

- File Serch wider scope Spelling card collapses like other sections, collapsed by default, with its score and sort kept in the header
- AI panel: Clear Chat empties the conversation, stopping a pending reply, so the next prompt starts fresh
- AI panel: a reply that only announces a next step is reported as no answer; answers say how many files they read; repeated reads don't use up answer rounds; broad questions list the project before searching and never guess words
- AI panel: a question for one match that stops early gets no note; a question for all matches says the AI ran out of steps before reading every file
- AI panel: a question that ran out of steps says in plain words that it may miss other problems
- AI panel: an edit that changed no file says so under its claim; rename_file renames and moves files with imports following, write_file refuses to copy a file, a question's replies stop at 2048 tokens, and "this project" no longer names the open file to the model
- AI panel: the agent renames and moves files with rename_file, the project tree's Rename, imports following, write_file refusing to copy a file; a question out of steps claims nothing it didn't read and says so; a question's replies stop at 2048 tokens, as MiMo looped until the 180 s timeout; "this project" no longer names the open file to the model

## 1.5.1 - 2026-11-23

- AI panel: pick the local model in its footer among MiMo 9B (default, 16 GB+), Qwen3 Coder 30B and Qwen 3.8 27B (32 GB+), picking one not downloaded downloading it; a question stopped by its step cap or a repeated call is answered from what the model read, in one last request offered no tool; the agent benchmark (FIDE_AI_BENCH, FIDE_AI_MODEL) measures any model
- AI commit message: the digest tells code moved, renamed or removed (declarations, tests) instead of reading it as added, and the message starts with an area or a verb as the project's recent subjects do; the replay test takes another repo and its staged change (FIDE_AI_REPLAY_REPO, FIDE_AI_REPLAY_STAGED)
- Widget States check (under evaluation in FIDE) with its one-click Fix States: the State beside its widget, the methods tests call that use nothing of it moved out for them to call, every other test statement reaching into it removed, and the State made private with State\<Foo> createState(), through Split Classes' planner; tasks changing the project's files (quick fixes without the AI, Split, the Analyzer tab's Move and Fix) block the app with BlockingTaskDialog, showing their step and Cancel, which stops them before the next file is written; ignore comments and findings of FIDE's checks read a declaration's line after its doc comment; the Analyzer tab's badge counts what its reviews found
- Widget States check (under evaluation in FIDE): a State apart from its widget, or public with no file of the app naming it, and each test reaching into one, an error, are quality issues Fix States fixes in one click through Split Classes' planner (statesOnly): it moves the State beside its widget, deleting the part file it empties, moves out the methods tests call that use nothing of it so they call them directly, removes every other test statement reaching into it with the tests, hooks, groups and imports left empty, and makes it private with State\<Foo> createState(), refusing what wouldn't compile; ignore comments and findings of FIDE's checks read a declaration's line after its doc comment; a quick fix writing nothing reports as info; the Analyzer tab's badge counts what its reviews found (follow, shared with followBusy)
- Widget States check (under evaluation in FIDE): a State apart from its widget, or public with no file of the app naming it, is a quality issue Fix States fixes, moving it beside its widget and making it private through Split Classes' planner (statesOnly), which deletes the part files it empties and honors the check's ignore comment; a widget's State is private to its widget, so each test line reaching into one is an error, "Tests reaching into States", explaining why and how to check the widget instead, with no AI fix (qwen3-coder swapped the checks for findsOneWidget); ignore comments and findings of FIDE's checks read a declaration's line after its doc comment; a quick fix writing nothing reports as info, not success; the Analyzer tab's badge counts what its reviews found, following them without starting one (follow, shared with followBusy)
- Widget States check (under evaluation in FIDE): a State apart from its widget, in a part file or a library of its own, or public with no other file naming it, is a quality issue on the overview, Info panel and light bulb; Fix States moves it beside its widget and makes it private through Split Classes' planner (statesOnly), which now deletes the part files it empties; the Analyzer tab's badge counts what its reviews found, following them without starting one (follow, shared with followBusy)
- Widgets and their State: a stateful widget's State is private and part of its widget everywhere (WidgetStates), Split Classes makes a public State private instead of moving it and moves a widget with its State, a project-wide Split Classes quick fix on the One class per file issue, which lists its files and explains the rule and its ignore comment, Repeated Widget Settings names a State's place after its widget, MainLayout's State private in its file, Rename's usage visitor shared (NameUses, NameLocator)
- DRY review: the tree's Rename points imports at the new name as File Layout's moves do, one way to open a file (openItem) and to check the project again (ProjectRefreshButton), hardcoded strings offer one AI fix, Repeated Widget Settings types renamed from Dry\*, ProjectPaths.relativeOf/absoluteOf, one name per action and every button and menu label in Title Case

## 1.5.0 - 2026-11-22

- Editor: CodeForge gets the SDK's Material localizations again (SdkMaterialLocalizations), imported from the SDK's own library so dart fix no longer rewrites them to material_ui's
- Analyzer tab: Repeated Widget Settings shows each place in a view or a widget, with File Layout's glyphs, told apart as File Layout does (FileLayoutAnalyzer.viewsOf), never by folder
- Git panel: a moved or renamed file is one row, new ← old path, staged or not (git pairs unstaged moves on a copy of the index), with its real line counts and diff, Stage/Unstage/Discard acting on both ends; File Layout moves, Split Classes and Repeated Widget Settings never add a Layers issue (ImportGraph judged by fCheck's validateLayers)
- AI commit message: the model reads a digest of the whole staged change (files, docs and declarations added, test names, then code) and the project's recent subjects as its style, instead of the head of the diff; FIDE_AI_REPLAY replays recent commits on the local model to measure it
- Analyzer tab: File Layout review moves screens to lib/views, pure widgets to lib/widgets and plain models to lib/models, rewriting every import (Move / Move All)
- Overview: the CocoaPods check joins the Supported platforms card, shown only with iOS or macOS, instead of its own Swift packages card
- Blend backdrop: spread its color spots across wide, short previews and images, each cell after the first shuffling and moving them so no pattern repeats
- Previews by code alone: Generate Previews builds the project's and packages' classes by following imports, no AI fallback; project localizations for previews without their own; no debug banner; button labels are short action names (rule in AGENTS.md)
- Left panel: Explorer is the first tab; dot files dimmed like hidden folders, keeping their Git colors
- Code completion and live errors from the Dart language server: completions, hover docs, parameter hints and diagnostics of the code as typed, one dart language-server per project, the open file's diagnostics merged with fCheck's findings, popups styled as menus with outline icons
- Project header and quality card: one ProjectHeader and ProjectQualityCard for the overview and the Info tab, large at two cards' width and compact in a side panel; side panel sections one larger gap apart

## 1.4.5 - 2026-11-21

- Title bar: light the quality bulb only for a score below 100% or a warning or error, not for information such as large files
- Project Overview: draw transparent over the workspace gradient, its cards floating there as the settings do; the island stays opaque only for an analysis failure, whose error color reads only on the surface

## 1.4.4 - 2026-11-21

- Localization panel: list the project's locales as the Status card does, add one from a language menu (then offer Translate with AI) or remove one (not the template nor a regional locale's fallback, deleting gen-l10n's leftover file); every key shows a row per locale, the template's first: its value, what fCheck finds missing with its Translate button, or the template's text the app shows where the key is intentionally the same, with the key's description saying why; the Status card counts fCheck's findings; the New Project wizard picks its languages with the same badges and creates only the ones chosen; Translate with AI reads a reply echoing the request's {key, text} items, which qwen3-coder sends for most short batches
- flutter_svg: 2.5.0
- Run Debug: Hot Reload and Hot Restart on a line under Stop while the app runs, so a live action no longer overflows a side panel of the default width
- Localization: detect and wire the app widget wherever lib builds it (MaterialApp/CupertinoApp/WidgetsApp, .router too), not only in main.dart; Wire the app adds just the missing arguments and the import only when used, honors nullable-getter, and looks the title up only when the ARB files have appTitle
- View as Markdown: editor toolbar toggle shows every Markdown file rendered or as text, saved across launches; going to a line shows that file's text; relative images load and file links open in the editor; .markdown files open as Markdown
- Remove CocoaPods: give launched processes a UTF-8 LANG when FIDE, opened from Finder, inherits no locale, so pod no longer fails with Encoding::CompatibilityError

## 1.4.3 - 2026-11-20

- DRY: one openPlace for search matches, callers, callees and Go to Definition (caret on the name), one name resolution for callers, callees, rename and Go to Definition, so writes (=, +=, ++) count as uses and get renamed, and explicit setters as callees
- Go to Definition: ⌘-click a name (Ctrl-click off macOS) or press F12 to jump to where the project declares it, resolved by the Dart analyzer with unsaved edits included; Edit menu item, shared overlay helper in the reference worker
- README: install steps per OS, the macOS build now signed and notarized

## 1.4.2 - 2026-11-20

- Release workflow signs the macOS build with Developer ID and notarizes it (hardened runtime, stapled ticket), so it opens without Open Anyway; README documents the signing secrets
- DRY review fixes: one Save (fixes ⌘S writing empty media files), one FileAction list, AI actions folded into Ask AI, shared side-panel tabs, stacked messages, toggle/badge/status-glyph/label consistency, token cleanup, shared non-UI helpers (imports, overlay analysis, parseDart, Debouncer, model/ARB/pubspec keys, SDK lookup)

## 1.4.1 - 2026-11-19

- Workspace gradient tints the panel surface with primary: brighter than the panels in dark mode (+20% contrast), darker blue in light mode up to the AA limit
- AI agent runs allowlisted flutter/dart/pod commands itself (run_command: pub chores, gen-l10n, fix, format, build_runner, pod) without a shell; Run tab's failed-build Errors offer Fix with AI

## 1.4.0 - 2026-11-19

- release.sh: push unpushed commits of main with the release instead of stopping; stop only when origin/main has commits not pulled
- Accessibility card on the Project Overview and an Accessibility view: elements judged at WCAG AA by kind and contrast range, each theme's color scheme and where it is defined, and every color the code writes, most used first
- accessibiility gate
- Every console output (Outdated Packages, Dependency Conflicts, Preview Failed, dart analyze) has a Clear button: OutputPanel.onClear is required, each owner drops its text
- Dependencies: keep Outdated/Conflicts output inside the section, and keep section header actions as icons in narrow panels (count hides, title ellipsizes) via PriorityRow.essentialTrailing
- Accessibility: every text and icon color reads at WCAG AA in both themes (solid badge/toast fills with white or black text via AppTheme.onFill, readable syntax colors incl. Atom One Light, visible operators, line numbers and hidden folders in onSurfaceVariant, subtler workspace glow under the title bar and settings, brighter terminal grey), guarded by color_contrast_test
- AI agent: an icon per step action (👓 read, ✏️ write, 🔍 search, 🔨 build…), tools answer with what the model would re-read for (edited lines, the code under each build error, where a failed replace's text is), replace_all for renames, and a 50-step cap
- AI panel: show each run of steps as one compact entry with repeats counted, stop clipping the hover copy toolbar, and stop the agent looping on a repeated call when nothing changed
- Fix Ollama "XML syntax error" on agent tool calls: check_build takes a parameter (qwen3-coder left parameterless calls unclosed), and retries tell the model its call was unreadable instead of resending the same request
- Faster local AI (analyze instead of build, bounded agent context, paged reads + search, streaming, warm-up, tool-call retry), opt-in Claude (in-app Anthropic sign-in or API key) / Bring-your-own AI providers in Settings › AI, and fix the template integration test's Ollama setup
- DRY follow-ups: one diff view (Git panel opens the editor's), one Upgrade via its quick fix, one pub outdated JSON model, Ollama readiness and setup shared with the wizard, Git refresh/push/pull ring from repo state, per-key Translate as an AI task, no spinners under ringing tabs, AppIcon.ai/fix and "… with AI" labels, Analyzer's "Repeated Widget Settings", one tooltip wait, "…" everywhere, shared URI/file/tree/path/config/version helpers, ProjectMetricsNotifier on PersistedNotifier
- DRY review: shared DropdownMenuButton, LoadingActionsProgress, RecentProjectIcon, DetailSection, CenterViewCloseButton, revealInFileManager; CommandRunner writes ✓/✗; Welcome buttons from AppCommand; real editor tooltip shortcuts; ReadableError, uniqueName, LocaleNumber.count, cached Dart SDK; drop dead Localize card, loading Retry, Preview "Clear" restart and OllamaInstaller.ensureReady
- Blue Update Button

## 1.3.0 - 2026-11-18

- fix build
- Add widget edits to the Outline's widget tree: Wrap with (Padding, Center, Expanded, SizedBox, Column, Row, Stack, Builder, or a named widget), Remove this widget, Swap with parent, Move up/down, formatted with the caret on the edited widget
- Fold the title bar's menus into one menu button when they don't fit beside the title (Linux and Windows), fixing the title bar overflow the Run menu caused at narrow windows

## 1.2.0 - 2026-11-18

- update "release.sh"
- Hot reload the app Run Debug runs: each save reloads it (restarting when a reload can't apply), Hot Reload/Hot Restart beside Stop and in a new Run menu (⌘\\ / ⇧⌘\\), apps run through a FlutterAppSession shared with Preview that stops them gracefully
- Make Info describe the selection (file, declaration with its callers and calls, widget preview) above project quality, and move package management into the Test tab
- Show the selected file's outline under its row in the Explorer and Organized trees, drop the Outline tab, make Info the first right tab describing the selected file then the project, and let a ringing tab's icon be the only spinner for its work

## 1.1.1 - 2026-11-18

- Panel toggles show or hide again instead of cycling Hide/Min/Max; ⌥-click a title-bar toggle to show its panel large
- Draw the image preview's color backdrop as soft spots of unrelated hues blended at random instead of a left-to-right rainbow, and rename it Blend
- Center the workspace glow on the middle of the active panel, measured where the layout puts it as panels hide, resize and the window or zoom change

## 1.1.0 - 2026-11-18

- update package - coverage: 1.16.1
- Auto update: check GitHub's latest release at launch and every 4 hours, announce it, and update in one click from the title bar or Settings, swapping the app once it quits and restarting it; Quit now exits on Windows too
- Ring the Preview, Analyzer, Info, Run and Test tab icons while their work runs, read through followBusy so a ring never starts the work it shows
- Outline the widget tree under each function returning widgets: widgets nested by the slot they fill, helper calls and widget variables as references
- Publish tagged releases straight away and delete the older ones in the Release job, so the README downloads always serve the latest build

## 1.0.2 - 2026-11-17

- A new build of 1.0.1, with no code changes

## 1.0.1 - 2026-11-17

- Name release builds without the version and link them from the README; publishing a release deletes the older ones, each Release run deletes earlier build artifacts
- Ring the AI tab icon while AI work runs (chat replies, tasks, Ollama setup): shared TaskRing, PanelTabSpec.busy, Ollama setup-running flag
- Add tool/release.sh to bump the pubspec version, check, build, tag and push; Release workflow checks the tag matches pubspec

## 1.0.0 - 2026-11-17

- First release: an IDE for Flutter projects with a project explorer, code and audio editors, live widget previews, build, run and test for each platform, Git, fCheck quality scores with quick fixes, localization, and a local AI assistant through Ollama
