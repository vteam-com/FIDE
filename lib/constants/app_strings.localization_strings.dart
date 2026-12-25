// ignore: fcheck_hardcoded_strings

part of 'app_strings.dart';

/// Text of the Strings tab: localization, ARB files, hardcoded strings,
/// translations and the Spelling check.
class LocalizationStrings {
  LocalizationStrings._();

  /// The components localization requires.
  static const List<String> localizationComponents = [
    'ARB files (translation files in lib/l10n/)',
    'Generated AppLocalizations class',
    'Integration in the app widget',
  ];

  /// Why [locale] can't be added: it has an ARB file already.
  static String localeHasArbFile(String locale) =>
      '$locale already has an ARB file';

  /// Why [locale] can't be removed: it has no ARB file.
  static String localeHasNoArbFile(String locale) => '$locale has no ARB file';

  /// Why the template [locale] can't be removed.
  static String localeIsTemplate(String locale) =>
      '$locale is the template the other locales fall back to';

  /// Why [locale] can't be removed before the [regional] locales falling
  /// back to it, listed.
  static String removeRegionalFirst(String regional, String locale) =>
      'Remove $regional first: it falls back to $locale';

  /// Why the app can't be wired for localization: no app widget in lib.
  static const String noAppWidget =
      'No MaterialApp, CupertinoApp or WidgetsApp found in lib';

  /// The `Ignore in Code` text: writing the comment that leaves a place
  /// out of a check.
  static const String ignoreInCode = 'Ignore in Code';

  /// The `ARB files are valid JSON` text.
  static const String arbValid = 'ARB files are valid JSON';

  /// The `App` text: what the app holds, apart from its tests, such as
  /// the words users read.
  static const String app = 'App';

  /// The `DartLanguageServer` text.
  static const String dartLanguageServer = 'DartLanguageServer';

  /// The `Data ids written in several places: name each once, so a typo in one copy can't break the code.` text.
  static const String repeatedDataIds =
      'Data ids written in several places: name each once, so a typo in one copy can\'t break the code.';

  /// The `Grouped by how the code uses each string, shown under it. FIDE fixes the checked strings at once; the AI fixes the others. Open a string to check it in the code.` text.
  static const String stringReviewIntro =
      'Grouped by how the code uses each string, shown under it. FIDE fixes the checked strings at once; the AI fixes the others. Open a string to check it in the code.';

  /// The `Initialize Localization` text: the Strings tab's task setting
  /// localization up.
  static const String initializeLocalization = 'Initialize Localization';

  /// The action listing the unknown words shown as right in the project's
  /// cSpell word list.
  static const String acceptAll = 'Accept All';

  /// The action writing Ignore in Code at every place of the unknown words
  /// shown.
  static const String ignore = 'Ignore';

  /// The `localize it, getting a BuildContext where it is shown if needed` text.
  static const String aiLocalizeString =
      'localize it, getting a BuildContext where it is shown if needed';

  /// The `Localized` text.
  static const String localized = 'Localized';

  /// The `make it a constant of DataKeys, the class holding the project's string constants` text.
  static const String aiMakeConstant =
      'make it a constant of DataKeys, the class holding the project\'s string constants';

  /// The `Next Steps` text.
  static const String nextSteps = 'Next Steps';

  /// The `Removed` text.
  static const String removed = 'Removed';

  /// What a failed locale removal names: `Failed to remove German: …`.
  static const String removeVerb = 'remove';

  /// What a failed locale addition names: `Failed to add German: …`.
  static const String addVerb = 'add';

  /// The step of wiring localization into the app widget, shown while it
  /// runs.
  static const String wiringApp = 'Wiring the app…';

  /// The tooltip of a fix button telling it takes [count] checked
  /// strings, [count] written in the user's locale.
  static String appliesToStrings(String count) =>
      'Checked strings it takes: $count';

  /// The tooltip of an unchecked checkbox picking an entry of a list.
  static const String select = 'Select';

  /// The tooltip of a checked checkbox picking an entry of a list.
  static const String unselect = 'Unselect';

  /// The `Share Strings` text.
  static const String shareStrings = 'Share Strings';

  /// The `Strings written in several places: name each once, so the copies can't drift apart.` text.
  static const String repeatedTexts =
      'Strings written in several places: name each once, so the copies can\'t drift apart.';

  /// The `We could not tell how these are used: check each one and pick its fix.` text.
  static const String unknownStringsExplanation =
      'We could not tell how these are used: check each one and pick its fix.';

  /// The `We think the code compares or looks these up; translating them would break it, so they should be constants.` text.
  static const String dataStringsExplanation =
      'We think the code compares or looks these up; translating them would break it, so they should be constants.';

  /// The `We think these are shown only inside another message; translate the whole message instead, one per caller.` text.
  static const String fragmentStringsExplanation =
      'We think these are shown only inside another message; translate the whole message instead, one per caller.';

  /// Checking every string of a group.
  static const String selectAll = 'Select All';

  /// Checking no string of a group.
  static const String selectNone = 'Select None';

  /// The tooltip of Accept All: the words a box shows listed as right.
  static const String acceptWordsShown = 'Accept Words Shown';

  /// The tooltip of Ignore: skipping whole the Dart files holding the
  /// words a box shows.
  static const String ignoreFilesOfWordsShown = 'Ignore Files Holding Them';

  /// The Spelling card's order by how often a word is written.
  static const String mostUsed = 'Most Used';

  /// The Spelling card's alphabetical order.
  static const String aToZ = 'A to Z';

  /// Open Word List's tooltip before the word list exists: Accept creates
  /// it at [path].
  static String noWordListYet(String path) =>
      'No word list yet: Accept creates $path';

  /// The flag of an ARB key whose English text other keys hold too.
  static const String duplicateText = 'Duplicate Text';

  /// An ARB key's template value when the template lacks the key.
  static const String notInTemplateFile = 'Not in the template file';

  /// A locale's value of a key fCheck finds missing.
  static const String missing = 'Missing';

  /// A locale's value of a key fCheck finds untranslated.
  static const String needsTranslation = 'Needs translation';

  /// A locale's value of a key its file lacks, while fCheck analyzes.
  static const String notInLocaleFile = "Not in this locale's file";

  /// Why a locale's file lacks a key on purpose: its text is the
  /// [template] language's, for [description] when given.
  static String intentionallySameAs(String template, String? description) =>
      'Intentionally the same as $template'
      '${description == null ? '' : ': $description'}';

  /// The title of the localization keys, naming their pane too.
  static const String keys = 'Keys';

  /// What the Strings tab says while the project's setup is checked.
  static const String checkingLocalization = 'Checking localization…';

  /// The Generate task's title, as its card's.
  static const String generateLocalizationClasses =
      'Generate Localization Classes';

  /// The Wire App task's button label and title.
  static const String wireApp = 'Wire App';

  /// The step of generating the localization classes.
  static const String runningGenL10n = 'Running flutter gen-l10n…';

  /// Adding the language named [language], such as its task's title.
  static String addNamed(String language) => 'Add $language';

  /// The step of adding the language [name].
  static String addingLocale(String name) => 'Adding $name…';

  /// The step of removing the language [name].
  static String removingLocale(String name) => 'Removing $name…';

  /// The confirmation of removing the language [name]: deleting [file]
  /// and its [translations].
  static String removeLocaleConfirmation(
    String file,
    String translations,
    String name,
  ) =>
      'Deletes $file and its $translations, then generates the '
      'localization classes again: the app no longer supports $name. '
      'This cannot be undone.';

  /// The section of the strings the app shows without localizing them.
  static const String unlocalizedStrings = 'Unlocalized Strings';

  /// The unlocalized strings section when it lists none.
  static const String everyStringLocalized = 'Every string is localized';

  /// The section of the project's locales.
  static const String locales = 'Locales';

  /// The Strings tab's title for a project that is not Flutter's.
  static const String notAFlutterProjectTitle = 'Not a Flutter Project';

  /// What the Strings tab says of a project that is not Flutter's.
  static const String notAFlutterProjectMessage =
      'The loaded project does not appear to be a Flutter project.';

  /// What the Strings tab says when checking localization failed.
  static const String localizationCheckFailed =
      'An error occurred while checking localization status.';

  /// The title of a project's partial localization setup.
  static const String localizationPartiallySetUp =
      'Localization Partially Set Up';

  /// What a partial localization setup lacks, before its components.
  static const String localizationPartialIntro =
      'Your Flutter project has some localization components set up, but '
      'others are missing. Localization requires three main components:';

  /// What heads a partial localization setup's checks.
  static const String currentStatus = "Here's the current status:";

  /// The check of the localization dependencies.
  static const String localizationDependenciesConfigured =
      'Localization dependencies configured';

  /// The check of pubspec.yaml's generate flag.
  static const String generateFlagConfigured =
      'Flutter generate flag configured';

  /// The check of the ARB files.
  static const String arbFilesExist = 'ARB files exist';

  /// The check of the generated localization classes.
  static const String generatedClassesExist = 'Generated classes exist';

  /// The check of the app widget's localization.
  static const String appIntegrationComplete = 'App integration complete';

  /// The card of ARB files holding invalid JSON.
  static const String malformedArbFiles = 'Malformed ARB Files';

  /// What [malformedArbFiles] tells to do.
  static const String malformedArbFilesDescription =
      'ARB files exist but contain invalid JSON. Check and repair the '
      'files in lib/l10n/, or recreate them with Initialize Localization.';

  /// What [generateLocalizationClasses] does.
  static const String generateLocalizationDescription =
      'Run flutter gen-l10n to create AppLocalizations class';

  /// Generating code, such as the localization classes.
  static const String generate = 'Generate';

  /// The card wiring the localizations into the app widget.
  static const String wireTheApp = 'Wire the App';

  /// What [wireTheApp] does.
  static const String wireTheAppDescription =
      'Add localization delegates and supported locales to the app widget, '
      'such as MaterialApp';

  /// The heading of the ARB keys below a partial setup.
  static const String arbFileManagement = 'ARB File Management';

  /// The keys' view when the project has no ARB file.
  static const String noArbFilesFound = 'No ARB files found';

  /// The hint of the localization keys' filter.
  static const String filterLocalizationKeys = 'Filter localization keys…';

  /// What heads the list of the ARB files holding invalid JSON.
  static const String arbFilesWithInvalidJson =
      'The following ARB files contain invalid JSON:';

  /// Adding a locale to the app.
  static const String addLocale = 'Add Locale';

  /// Removing the locale named [language].
  static String removeNamed(String language) => 'Remove $language';

  /// The string review dialog's title.
  static const String hardcodedStrings = 'Hardcoded Strings';

  /// Accept All's outcome: [words], counted, added to [file].
  static String acceptedWordsIn(String words, String file) =>
      'Accepted $words in $file';

  /// Ignore's step on [what], a word or how many.
  static String ignoring(String what) => 'Ignoring $what…';

  /// Ignore's outcome: [what] ignored in [files], counted.
  static String ignoredIn(String what, String files) =>
      'Ignored $what in $files';

  /// The question confirming Ignore on [files], counted, holding [words],
  /// counted: writing [comment] atop each.
  static String ignoreFilesQuestion(
    String comment,
    String files,
    String words,
  ) =>
      'Writes `$comment` atop the $files holding the $words shown, so the '
      'check skips their every word, and removes the comments there '
      'skipping a single line.';

  /// The Spelling card's filter hint.
  static const String filterWords = 'Filter words…';

  /// The Spelling card's summary: [unknown] words in [files] at [places]
  /// of [distinct] checked, the word list at [wordList].
  static String spellingSummary({
    required String unknown,
    required String files,
    required String places,
    required String distinct,
    required String wordList,
  }) =>
      '$unknown in $files, $places, of $distinct checked; the score counts '
      "the app's, what users read, apart from the tests'. Tap a word to "
      'list its places; Rename replaces it everywhere, Accept lists a '
      "right word in $wordList, which VS Code's spell checker reads too, "
      'and Ignore in Code leaves its places alone, such as dummy data in a '
      'test.';

  /// The question confirming Accept All of [words], counted, into [file].
  static String acceptWordsQuestion(String words, String file) =>
      'Adds the $words shown to the word list in $file, shared with VS '
      "Code's spell checker.";

  /// The `share the strings` text.
  static const String shareTheStrings = 'share the strings';

  /// The `Rewriting the strings…` text.
  static const String rewritingTheStrings = 'Rewriting the strings…';

  /// The `Added` text.
  static const String added = 'Added';

  /// The `generate the classes` text.
  static const String generateTheClasses = 'generate the classes';

  /// The `Localization classes generated successfully!` text.
  static const String localizationClassesGeneratedSuccessfully =
      'Localization classes generated successfully!';

  /// The `initialize localization` text.
  static const String initializeLocalizationAction = 'initialize localization';

  /// The `Localization system initialized and {appFile} updated suc…` text, given its values.
  static String localizationInitialized(String appFile) =>
      'Localization system initialized and $appFile updated '
      'successfully!';

  /// The `wire the app` text.
  static const String wireTheAppAction = 'wire the app';

  /// The `{appFile} updated successfully!` text, given its values.
  static String appFileUpdatedSuccessfully(String appFile) =>
      '$appFile updated successfully!';

  /// The `load the ARB files` text.
  static const String loadTheArbFiles = 'load the ARB files';

  /// The `Checking the spelling…` text.
  static const String checkingTheSpelling = 'Checking the spelling…';

  /// The `Repeated Strings` text.
  static const String repeatedStrings = 'Repeated Strings';

  /// The `No string is written in several places` text.
  static const String noStringIsWrittenIn =
      'No string is written in several places';

  /// The `The same English text under several keys of {templatePath…` text, given its values.
  static String theSameEnglishTextUnderSeveral(String templatePath) =>
      'The same English text under several keys of $templatePath: each '
      'key is translated apart.';

  /// The `'{value}'{factSeparator}{places} in {files}` text, given its values.
  static String repeatedStringPlaces(
    String value,
    String factSeparator,
    String places,
    String files,
  ) => "'$value'$factSeparator$places in $files";

  /// The `Names {repeatedStrings} once as constants (data ids in {d…` text, given its values.
  static String namesRepeatedStringsOnceAsConstantsData(
    String repeatedStrings,
    String dataKeysName,
    String appStringsName,
  ) =>
      'Names $repeatedStrings once as constants (data ids in '
      '$dataKeysName, text in $appStringsName) and refers to them in '
      'each place.';

  /// The `Setup Localization` text.
  static const String setupLocalization = 'Setup Localization';

  /// The `Your Flutter project needs localization setup.` text.
  static const String yourFlutterProjectNeedsLocalization =
      'Your Flutter project needs localization setup.';

  /// The `After setup, use AppLocalizations.of(context) to display…` text.
  static const String afterSetupUseAppLocalizationsOf =
      'After setup, use AppLocalizations.of(context) to display '
      'localized strings in your widgets.';

  /// The `Automatically configure everything needed for localization` text.
  static const String automaticallyConfigureEverythingNeededFor =
      'Automatically configure everything needed for localization';

  /// The `Add flutter_localizations & intl packages` text.
  static const String addFlutterLocalizationsIntlPackages =
      'Add flutter_localizations & intl packages';

  /// The `Create l10n directory and ARB files` text.
  static const String createL10nDirectoryAndArb =
      'Create l10n directory and ARB files';

  /// The `Generate AppLocalizations class` text.
  static const String generateAppLocalizationsClass =
      'Generate AppLocalizations class';

  /// The `Initialize` text.
  static const String initialize = 'Initialize';

  /// The `; moved {movedCode} to their own file and updated {files}` text, given its values.
  static String movedMovedCodeToTheirOwnFile(String movedCode, String files) =>
      '; moved $movedCode to their own file and updated $files';

  /// The `Migrated {keys} in {locales} to ARB{moved}` text, given its values.
  static String migratedKeysInLocalesToArb(
    String keys,
    String locales,
    String moved,
  ) => 'Migrated $keys in $locales to ARB$moved';

  /// The `Presentation` text.
  static const String presentation = 'Presentation';

  /// The `We think users read these, so they should be translated.` text.
  static const String weThinkUsersReadThese =
      'We think users read these, so they should be translated.';

  /// The `Fragments` text.
  static const String fragments = 'Fragments';

  /// The `have each caller pass one whole localized message instead` text.
  static const String haveEachCallerPassOne =
      'have each caller pass one whole localized message instead';

  /// The `localize it if users read it, otherwise make it a constant` text.
  static const String localizeItIfUsersRead =
      'localize it if users read it, otherwise make it a constant';

  /// The `No string changed` text.
  static const String noStringChanged = 'No string changed';

  /// The `{action} {strings} in {files}` text, given its values.
  static String actionStringsInFiles(
    String action,
    String strings,
    String files,
  ) => '$action $strings in $files';

  /// The `{done}; left {localized}: {reasons}` text, given its values.
  static String doneLeftLocalizedReasons(
    String done,
    String localized,
    String reasons,
  ) => '$done; left $localized: $reasons';

  /// The `Translated` text.
  static const String translated = 'Translated';

  /// The `Translating {value}–{value2} of {keys} into {language}…` text, given its values.
  static String translatingBatch(
    int value,
    int value2,
    String keys,
    String language,
  ) => 'Translating $value–$value2 of $keys into $language…';

  /// The `Already migrated to ARB` text.
  static const String alreadyMigratedToArb = 'Already migrated to ARB';

  /// The `Every translation in {generatedFilePath} and its locale f…` text, given its values.
  static String migrateToArbQuestion(String generatedFilePath, String value) =>
      'Every translation in $generatedFilePath and its locale files '
      'moves to the ARB files, ${value}and flutter gen-l10n '
      'regenerates the classes. If the project ends up with more '
      'analyzer errors, every file is restored.';

  /// The `generate localization classes` text.
  static const String generateLocalizationClassesAction =
      'generate localization classes';

  /// The `Nothing to translate` text.
  static const String nothingToTranslate = 'Nothing to translate';

  /// The `The local model translates {keys} into {languages} in sho…` text, given its values.
  static String theLocalModelTranslatesKeysInto(
    String keys,
    String languages,
  ) =>
      'The local model translates $keys into $languages in short '
      'batches, keeping every {placeholder}; FIDE writes the ARB files '
      'and regenerates the classes.';

  /// The `Made constants of` text.
  static const String madeConstantsOf = 'Made constants of';

  /// The `Adding flutter_localizations and intl packages…` text.
  static const String addingFlutterLocalizationsAndIntl =
      'Adding flutter_localizations and intl packages…';

  /// The `Configuring pubspec.yaml…` text.
  static const String configuringPubspecYaml = 'Configuring pubspec.yaml…';

  /// The `Creating template ARB files…` text.
  static const String creatingTemplateArbFiles = 'Creating template ARB files…';

  /// The `Generating localization classes…` text.
  static const String generatingLocalizationClasses =
      'Generating localization classes…';

  /// The `add {package}` text, given its values.
  static String addPackage(String package) => 'add $package';

  /// The `Passing lookups` text.
  static const String passingLookups = 'Passing lookups';

  /// The `{label}, the default` text, given its values.
  static String labelTheDefault(String label) => '$label, the default';

  /// The `repeated string` text.
  static const String repeatedString = 'repeated string';

  /// The `{moved} move to their own file,` text, given its values.
  static String movedMoveToTheirOwnFile(String moved) =>
      '$moved move to their own file, ';

  /// The `Cannot generate localization classes. Please ensure your…` text.
  static const String cannotGenerateLocalizationClassesPlease =
      'Cannot generate localization classes. Please ensure your '
      'pubspec.yaml has "generate: true" properly indented under the '
      'flutter section, run "flutter pub get", and restart your IDE. '
      'Example:\n\nflutter:\n  generate: true\n  uses-material-design: '
      'true';

  /// The `only takes strings without a BuildContext` text.
  static const String onlyTakesStringsWithoutA =
      'only takes strings without a BuildContext';

  /// The `{fixLabel} has no rewriter` text, given its values.
  static String fixLabelHasNoRewriter(String fixLabel) =>
      '$fixLabel has no rewriter';

  /// The `in files that do not parse` text.
  static const String inFilesThatDoNot = 'in files that do not parse';

  /// The `in part files` text.
  static const String inPartFiles = 'in part files';

  /// The `in files changed since the analysis` text.
  static const String inFilesChangedSinceThe =
      'in files changed since the analysis';

  /// The `left unchecked` text.
  static const String leftUnchecked = 'left unchecked';

  /// The `with interpolations` text.
  static const String withInterpolations = 'with interpolations';

  /// The `not picked` text.
  static const String notPicked = 'not picked';

  /// The `Making constants` text.
  static const String makingConstants = 'Making constants';

  /// The `No {stem}_{templateLocale}.dart to migrate from` text, given its values.
  static String noStemTemplateLocaleDartToMigrate(
    String stem,
    String templateLocale,
  ) => 'No ${stem}_$templateLocale.dart to migrate from';

  /// The `Migration undone: {error}` text, given its values.
  static String migrationUndoneError(String error) =>
      'Migration undone: $error';

  /// The `Unexpected template ARB name {templateArbFile}` text, given its values.
  static String unexpectedTemplateArbName(String templateArbFile) =>
      'Unexpected template ARB name $templateArbFile';

  /// The `These keys are not plain strings and need a manual move:…` text, given its values.
  static String theseKeysAreNotPlainStrings(String unsupported) =>
      'These keys are not plain strings and need a manual move: '
      '$unsupported';

  /// The `the project would have {value} more analyzer errors` text, given its values.
  static String theProjectWouldHaveValueMore(int value) =>
      'the project would have $value more analyzer errors';

  /// The `without a BuildContext` text.
  static const String withoutABuildContext = 'without a BuildContext';

  /// The `with braces` text.
  static const String withBraces = 'with braces';

  /// The `Localizing strings` text.
  static const String localizingStrings = 'Localizing strings';

  /// The `Translations live in {generatedFilePath}, not in the ARB…` text, given its values.
  static String translationsLiveOutsideArb(String generatedFilePath) =>
      'Translations live in $generatedFilePath, not in the ARB files: '
      'migrate them to ARB first';

  /// The `No valid {templatePath}: set up localization first` text, given its values.
  static String noValidTemplatePathSetUpLocalization(String templatePath) =>
      'No valid $templatePath: set up localization first';
}
