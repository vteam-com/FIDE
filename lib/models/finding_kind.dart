import 'package:fcheck/fcheck.dart' as fcheck;
import 'package:fide/constants/app_strings.dart';

/// A kind of problem FIDE's analyses find in a project, as the AI agent's
/// `project_findings` takes it, so the model asks for what code found
/// instead of reading the files for it.
enum FindingKind {
  /// Every kind, a few findings of each.
  all('all', AiStrings.findingsOfAll),

  /// Words no dictionary knows.
  spelling('spelling', AiStrings.findingsOfSpelling),

  /// Code nothing uses, and parameters every call gives the same value.
  deadCode('dead_code', AiStrings.findingsOfDeadCode),

  /// Code written twice.
  duplicateCode('duplicate_code', AiStrings.findingsOfDuplicateCode),

  /// Hardcoded text and incomplete translations.
  strings('strings', AiStrings.findingsOfStrings),

  /// Imports going against the layers, cycles included.
  layers('layers', AiStrings.findingsOfLayers),

  /// Keys and passwords written in the code.
  secrets('secrets', AiStrings.findingsOfSecrets),

  /// Colors too close to their background to read.
  contrast('contrast', AiStrings.findingsOfContrast),

  /// Packages outdated, at risk, weak or unused.
  packages('packages', AiStrings.findingsOfPackages),

  /// Code no test runs.
  coverage('coverage', AiStrings.findingsOfCoverage),

  /// How the code is written: magic numbers, documentation, order, size.
  codeStyle('code_style', AiStrings.findingsOfCodeStyle);

  /// Creates the kind the model names [id], finding [about].
  const FindingKind(this.id, this.about);

  /// What the model names the kind.
  final String id;

  /// What the kind finds, a phrase such as `code nothing uses`.
  final String about;

  /// What a model writes between an [id]'s words instead of `_`.
  static final RegExp _separator = RegExp(r'[\s-]+');

  /// The kind [written] names, whatever its case, `dead code` and
  /// `dead-code` read as `dead_code`; null when it names none.
  static FindingKind? named(String written) {
    final id = written.trim().toLowerCase().replaceAll(_separator, '_');
    return values.where((kind) => kind.id == id).firstOrNull;
  }

  /// The kind of what fCheck's [domain] finds; [codeStyle] for an issue of
  /// no analyzer, such as the checks its ignore comments bypass.
  static FindingKind ofDomain(fcheck.AnalyzerDomain? domain) =>
      switch (domain) {
        fcheck.AnalyzerDomain.deadCode => deadCode,
        fcheck.AnalyzerDomain.duplicateCode => duplicateCode,
        fcheck.AnalyzerDomain.hardcodedStrings ||
        fcheck.AnalyzerDomain.localization => strings,
        fcheck.AnalyzerDomain.layers => layers,
        fcheck.AnalyzerDomain.secrets => secrets,
        fcheck.AnalyzerDomain.codeSize ||
        fcheck.AnalyzerDomain.documentation ||
        fcheck.AnalyzerDomain.magicNumbers ||
        fcheck.AnalyzerDomain.oneClassPerFile ||
        fcheck.AnalyzerDomain.sourceSorting ||
        fcheck.AnalyzerDomain.widgetState ||
        null => codeStyle,
      };
}
