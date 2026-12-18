import 'package:fcheck/fcheck.dart' as fcheck;
import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/quality_issue.dart';
import 'package:fide/models/quality_issue.quality_finding.dart';
import 'package:fide/models/quick_fix.dart';
import 'package:fide/models/source_location.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/models/string_review.dart';
import 'package:fide/models/widget_state_issues.dart';
import 'package:path/path.dart' as p;

/// fCheck's results as [QualityIssue]s: one per analyzer that lowered the
/// score, with its findings and, where one applies, the best practice
/// that fixes them.
extension QualityIssues on fcheck.ProjectMetrics {
  /// Keys named in the guidance of an out-of-sync generated class.
  static const int _maxListedKeys = 3;

  /// The [qualityIssues] of each analysis, worked out once: fCheck's
  /// metrics never change once made, and every finding's path is
  /// normalized on the way.
  static final Expando<List<QualityIssue>> _qualityIssuesOf = Expando();

  /// The [stringIssues] of each analysis, worked out once, as
  /// [_qualityIssuesOf].
  static final Expando<List<QualityIssue>> _stringIssuesOf = Expando();

  /// How to localize hardcoded strings.
  static const String _hardcodedStringsGuidance =
      'Text shown to users belongs in the ARB files so it can be '
      'translated:\n\n'
      '1. Add the string to the template ARB file (`lib/l10n/app_en.arb`) '
      'under a descriptive camelCase key, with a `@key` description.\n'
      '2. Add the same key to every other ARB file.\n'
      '3. Read it with `AppLocalizations.of(context)!.yourKey`; a string '
      'with values uses an ARB placeholder such as `{count}`.\n'
      '4. Text users never see (data ids such as Firestore collection and '
      'field names, date formats, map keys, log messages) becomes a named '
      'constant instead.';

  /// What to do before [_hardcodedStringsGuidance] when the project has no
  /// localization yet.
  static const String _setUpLocalizationGuidance =
      'The project is not localized yet: set up `flutter_localizations`, '
      '`generate: true` and `lib/l10n/app_en.arb` first (the Localization '
      'tab does it for you).\n\n';

  /// Why a file declares one public class, and how a stateful widget's
  /// two classes count as one.
  static const String _oneClassPerFileGuidance =
      'A file declares one public class, named as the file, so each class '
      'is found by its file name and imported alone.\n\n'
      '${WidgetStateIssues.twoClasses}: it lives in the widget\'s file, '
      'private (`_FooState`), and the pair counts as one class. A `State` '
      'stays ${WidgetStateIssues.publicOnlyWhen}; a test reaching into it '
      'can check the widget itself instead.\n\n'
      'To keep a file as it is, start it with '
      '`// ignore: fcheck_one_class_per_file`, before any code: fCheck and '
      'Split Classes leave it alone, and the score counts it as a bypassed '
      'check.';

  /// How to complete translations.
  static const String _localizationGuidance =
      'Every key of the template ARB file needs a real translation in each '
      'language: add missing or empty keys, translate text still in the '
      'base language, keep every `{placeholder}` of the template, and '
      'remove duplicate or unused keys.';

  /// The absolute, normalized path of a finding's [path], which fCheck
  /// gives absolute or relative to the analyzed folder.
  String absolutePathOf(String path) =>
      p.normalize(p.join(analysisRootPath, path));

  /// The issue of the analyzer named [domain], or null when it found
  /// nothing that lowered the score.
  QualityIssue? issueFor(fcheck.AnalyzerDomain domain) {
    final key = domain.configName;
    final deduction = analyzerDeductionPercents[key] ?? 0;
    for (final analyzer in analyzerScores) {
      if (analyzer.key == key && analyzer.issueCount > 0 && deduction > 0) {
        return _issue(analyzer, deduction);
      }
    }
    return null;
  }

  /// The hardcoded-string and localization issues, the ones the Localize
  /// panel helps fix; the same list each time it is asked of these
  /// metrics.
  List<QualityIssue> get stringIssues =>
      _stringIssuesOf[this] ??= List.unmodifiable([
        ?_localizationSyncIssue,
        ?issueFor(fcheck.AnalyzerDomain.hardcodedStrings),
        ?issueFor(fcheck.AnalyzerDomain.localization),
      ]);

  /// Every analyzer that lowered the score, largest deduction first, then
  /// the checks bypassed by ignore comments; the same list each time it is
  /// asked of these metrics.
  List<QualityIssue> get qualityIssues =>
      _qualityIssuesOf[this] ??= List.unmodifiable(_allQualityIssues);

  /// [qualityIssues], worked out.
  List<QualityIssue> get _allQualityIssues {
    final deductions = analyzerDeductionPercents;
    final failing =
        analyzerScores
            .where(
              (analyzer) =>
                  analyzer.issueCount > 0 && deductions[analyzer.key]! > 0,
            )
            .toList()
          ..sort((a, b) => deductions[b.key]!.compareTo(deductions[a.key]!));
    return [
      for (final analyzer in failing)
        if (analyzer.key == fcheck.AnalyzerDomain.widgetState.configName)
          ..._widgetStateIssues(deductions[analyzer.key]!)
        else
          _issue(analyzer, deductions[analyzer.key]!),
      if (suppressionPenaltyPoints > 0)
        QualityIssue(
          label: 'Checks bypassed: -${suppressionPenaltyPoints.localized}%',
        ),
    ];
  }

  /// Translations living in a hand-written Dart class instead of the ARB
  /// files, which `flutter gen-l10n` would drop; null when in sync.
  QualityIssue? get _localizationSyncIssue {
    final sync = localizationSync;
    if (sync == null || sync.isInSync) return null;
    final file = p.basename(sync.generatedFilePath);
    final parts = [
      if (sync.generatedOnlyKeys.isNotEmpty)
        sync.generatedOnlyKeys.length.count(AppStrings.keyNoun),
      if (sync.handWrittenMembers.isNotEmpty)
        sync.handWrittenMembers.length.count(AppStrings.handWrittenMemberNoun),
    ];
    return QualityIssue(
      tone: StatusTone.error,
      label: 'Translations live in $file, not ARB (${parts.join(', ')})',
      guidance:
          '`flutter gen-l10n` writes `$file` from the ARB files, so anything '
          'only in the Dart file is lost the next time it runs: '
          '${sync.handWrittenMembers.isEmpty ? '' : '`${sync.handWrittenMembers.join('`, `')}`, '}'
          '${sync.generatedOnlyKeys.take(_maxListedKeys).map((key) => '`$key`').join(', ')}'
          '${sync.generatedOnlyKeys.length > _maxListedKeys ? '…' : ''}.\n\n'
          'Move every translation into the ARB files once (one per '
          'language), keep hand-written helpers in their own file, and edit '
          'only the ARB files from then on.',
      rootPath: analysisRootPath,
      quickFixes: const [QuickFix.migrateToArb],
    );
  }

  /// The best practice fixing the findings of [domain]; none when null.
  String? _guidance(fcheck.AnalyzerDomain? domain) => switch (domain) {
    fcheck.AnalyzerDomain.hardcodedStrings =>
      usesLocalization
          ? _hardcodedStringsGuidance
          : '$_setUpLocalizationGuidance$_hardcodedStringsGuidance',
    fcheck.AnalyzerDomain.localization => _localizationGuidance,
    fcheck.AnalyzerDomain.oneClassPerFile => _oneClassPerFileGuidance,
    _ => null,
  };

  /// What the AI agent does to [domain]'s findings, whose issue offers
  /// [quickFixes]: localize hardcoded strings and fix the rest; none for
  /// hardcoded strings a string fix applies to, whose review hands the AI
  /// only the strings no fix rewrites, nor for translations, which
  /// Translate with AI handles key by key, nor for sorting and splitting
  /// classes, which Sort Members and Split Classes do, nor for magic
  /// numbers, which Make Number Constants names, nor for an analyzer
  /// FIDE doesn't know, until it is decided whether code can fix it.
  String? _aiVerb(fcheck.AnalyzerDomain? domain, List<QuickFix> quickFixes) =>
      switch (domain) {
        fcheck.AnalyzerDomain.hardcodedStrings =>
          StringFix.anyIn(quickFixes) ? null : AppStrings.localize,
        // Translate with AI asks the model per key instead of the agent
        fcheck.AnalyzerDomain.localization => null,
        // Sorting is mechanical: fCheck's sorter does it at once
        fcheck.AnalyzerDomain.sourceSorting => null,
        // So is splitting: Split Classes does it, State classes too
        fcheck.AnalyzerDomain.oneClassPerFile => null,
        // And removing what nothing uses: Remove Dead Code does it
        fcheck.AnalyzerDomain.deadCode => null,
        // Fix States fixes it, through its own issues
        fcheck.AnalyzerDomain.widgetState => null,
        // Make Number Constants names them: the local model, asked to,
        // filled the disk and left the project broken after 10 minutes
        fcheck.AnalyzerDomain.magicNumbers => null,
        // What only judgment can fix: how to cut, name, document or
        // restructure the code
        fcheck.AnalyzerDomain.codeSize ||
        fcheck.AnalyzerDomain.layers ||
        fcheck.AnalyzerDomain.secrets ||
        fcheck.AnalyzerDomain.duplicateCode ||
        fcheck.AnalyzerDomain.documentation => AppStrings.fix,
        // An analyzer FIDE doesn't know yet: no AI until decided, as code
        // may fix it; a domain fCheck adds fails to compile here, so it is
        null => null,
      };

  /// The fixes FIDE applies itself to [domain]'s findings: those offered
  /// for the analyzer that apply to these metrics.
  List<QuickFix> _quickFixes(fcheck.AnalyzerDomain? domain) => [
    if (domain != null)
      for (final fix in QuickFix.values)
        if (fix.domain == domain && fix.appliesTo(this)) fix,
  ];

  /// [analyzer]'s issue, costing [deduction] percent of the score.
  QualityIssue _issue(
    fcheck.AnalyzerScoreBreakdown analyzer,
    double deduction,
  ) {
    final domain = fcheck.AnalyzerDomain.values
        .where((domain) => domain.configName == analyzer.key)
        .firstOrNull;
    final findings = _findings(domain);
    final quickFixes = _quickFixes(domain);
    // The count the issue's findings list shows; fCheck counts some
    // analyzers differently, such as localization by language
    final count = findings.isEmpty ? analyzer.issueCount : findings.length;
    return QualityIssue(
      label: QualityIssue.deductionLabel(
        analyzer.label,
        deduction,
        count.count(AppStrings.issueNoun),
      ),
      title: analyzer.label,
      guidance: _guidance(domain),
      aiVerb: _aiVerb(domain, quickFixes),
      findings: findings,
      rootPath: analysisRootPath,
      quickFixes: quickFixes,
    );
  }

  /// The widget state check's issues, each when it has findings, sharing
  /// its [deduction] by their counts: one listing every `State` out of
  /// place, and one listing, as errors, every test line reaching into a
  /// `State`; Fix States fixes both, so neither is for the AI.
  List<QualityIssue> _widgetStateIssues(double deduction) {
    QualityIssue? issueOf({
      required bool inTest,
      required String title,
      required String guidance,
      required String counted,
      StatusTone tone = StatusTone.warning,
    }) {
      final found = [
        for (final issue in widgetStateIssues)
          if (issue.isInTest == inTest) issue,
      ];
      if (found.isEmpty) return null;
      return QualityIssue(
        label: QualityIssue.deductionLabel(
          title,
          deduction * found.length / widgetStateIssues.length,
          found.length.count(counted),
        ),
        title: title,
        tone: tone,
        guidance: guidance,
        rootPath: analysisRootPath,
        findings: [
          for (final issue in found)
            _finding(issue.filePath, issue.lineNumber, issue.message),
        ],
        quickFixes: [
          if (found.any((issue) => issue.isFixableByCode)) QuickFix.fixStates,
        ],
        // Code moves, renames and removes them: the local model, asked to
        // rewrite such tests, swapped each check for a bare `findsOneWidget`
        aiVerb: null,
      );
    }

    return [
      ?issueOf(
        inTest: false,
        title: WidgetStateIssues.title,
        guidance: WidgetStateIssues.guidance,
        counted: AppStrings.issueNoun,
      ),
      ?issueOf(
        inTest: true,
        title: WidgetStateIssues.testsTitle,
        guidance: WidgetStateIssues.testsGuidance,
        counted: 'test line',
        tone: StatusTone.error,
      ),
    ];
  }

  /// Where [domain] found its issues; none for analyzers without
  /// locations, such as code size.
  List<QualityFinding> _findings(fcheck.AnalyzerDomain? domain) =>
      switch (domain) {
        fcheck.AnalyzerDomain.hardcodedStrings => [
          for (final issue in hardcodedStringIssues)
            _finding(issue.filePath, issue.lineNumber, '"${issue.value}"'),
        ],
        fcheck.AnalyzerDomain.localization => [
          for (final issue in localizationIssues)
            for (final detail in issue.details)
              _finding(
                detail.filePath,
                detail.lineNumber,
                '${issue.languageName}: ${detail.key} '
                '(${detail.problemType.name})',
              ),
        ],
        fcheck.AnalyzerDomain.oneClassPerFile => [
          for (final file in fileMetrics)
            if (!file.isOneClassPerFileCompliant)
              _finding(
                file.path,
                null,
                '${file.classCount.localized} public classes',
              ),
        ],
        fcheck.AnalyzerDomain.magicNumbers => [
          for (final issue in magicNumberIssues)
            _finding(issue.filePath, issue.lineNumber, issue.value),
        ],
        fcheck.AnalyzerDomain.sourceSorting => [
          for (final issue in sourceSortIssues)
            _finding(issue.filePath, issue.lineNumber, issue.description),
        ],
        fcheck.AnalyzerDomain.layers => [
          for (final issue in layersIssues)
            _finding(issue.filePath, null, issue.message),
        ],
        fcheck.AnalyzerDomain.secrets => [
          for (final issue in secretIssues)
            if (issue.filePath case final path?)
              _finding(path, issue.lineNumber, issue.secretType ?? 'secret'),
        ],
        fcheck.AnalyzerDomain.deadCode => [
          for (final issue in deadCodeIssues)
            _finding(issue.filePath, issue.lineNumber, issue.name),
        ],
        fcheck.AnalyzerDomain.duplicateCode => [
          for (final issue in duplicateCodeIssues)
            _finding(
              issue.firstFilePath,
              issue.firstLineNumber,
              '${issue.firstSymbol} duplicates ${issue.secondSymbol} in '
              '${p.basename(issue.secondFilePath)}',
            ),
        ],
        fcheck.AnalyzerDomain.documentation => [
          for (final issue in documentationIssues)
            _finding(issue.filePath, issue.lineNumber, issue.subject),
        ],
        _ => const [],
      };

  /// A finding at [line] of [path], which fCheck gives absolute or
  /// relative to the analyzed folder; a missing line is the first.
  QualityFinding _finding(String path, int? line, String text) =>
      QualityFinding(
        location: SourceLocation(absolutePathOf(path), line ?? 1),
        text: text,
      );
}
