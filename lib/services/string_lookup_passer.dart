import 'dart:io';

import 'package:fcheck/fcheck.dart' as fcheck;
import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/arb_keys.dart';
import 'package:fide/models/hardcoded_string.dart';
import 'package:fide/models/localization_plan.dart';
import 'package:fide/models/lookup_field.dart';
import 'package:fide/models/lookup_plan.dart';
import 'package:fide/models/lookup_rewrite.dart';
import 'package:fide/models/readable_error.dart';
import 'package:fide/models/string_rewrite.dart';
import 'package:fide/services/arb_service.dart';
import 'package:fide/services/code_formatter.dart';
import 'package:fide/services/compile_checker.dart';
import 'package:fide/services/l10n_generator.dart';
import 'package:fide/services/lookup_field_resolver.dart';
import 'package:fide/services/string_localizer.dart';

/// Localizes hardcoded strings passed, where no `BuildContext` is, to a
/// widget's `String` field, without AI: [plan] finds the field each fills
/// through the resolved analysis of a [LookupFieldResolver], and [apply] turns
/// the fields into lookup functions the widgets call with their context,
/// passes lookups of new ARB keys in place of the strings, regenerates the
/// localizations class, and keeps the change only if it compiles.
class StringLookupPasser {
  /// Creates a passer resolving fields through [_fields], checking the
  /// change compiles through [_compiler], regenerating through
  /// [_generator], formatting through [_formatter] and reading the
  /// template ARB file with [_arb].
  const StringLookupPasser(
    this._fields,
    this._compiler,
    this._generator,
    this._formatter,
    this._arb,
  );

  final ArbService _arb;

  final CompileChecker _compiler;

  final LookupFieldResolver _fields;

  final CodeFormatter _formatter;

  final L10nGenerator _generator;

  /// The strings [localization] cannot look up for lack of a
  /// `BuildContext` that fill a widget's `String` field which can become a
  /// lookup function, and why the others cannot.
  Future<LookupPlan> plan(LocalizationPlan localization) async {
    final strings = [
      for (final MapEntry(key: string, value: reason)
          in localization.rejected.entries)
        if (reason == StringLocalizer.noContext &&
            string.role != fcheck.HardcodedStringRole.data &&
            string.role != fcheck.HardcodedStringRole.fragment)
          string,
    ];
    final candidates = <HardcodedString, LookupField>{};
    final rejected = <HardcodedString, String>{};
    if (strings.isEmpty) {
      return LookupPlan(candidates: candidates, rejected: rejected);
    }
    final List<LookupSiteField> found;
    try {
      // One request for all, so a field filled by many strings is looked
      // up once
      found = await _fields.lookupFields([
        for (final string in strings)
          (filePath: string.path, offset: string.site.offset),
      ]);
    } on Exception catch (e) {
      final reason = ReadableError.describe(e);
      return LookupPlan(
        candidates: candidates,
        rejected: {for (final string in strings) string: reason},
      );
    }
    for (final (index, string) in strings.indexed) {
      final (:field, :error) = found[index];
      if (field != null) {
        candidates[string] = field;
      } else {
        rejected[string] = ReadableError.describe(Exception(error));
      }
    }
    return LookupPlan(candidates: candidates, rejected: rejected);
  }

  /// Turns the fields the [selected] strings of [lookups] fill into lookup
  /// functions, every string passed to them becoming a lookup; throws,
  /// changing nothing, when the result would not compile.
  Future<StringRewrite> apply(
    LocalizationPlan localization,
    LookupPlan lookups,
    Iterable<HardcodedString> selected,
  ) async {
    final fields = [for (final string in selected) lookups.candidates[string]!];
    final paths = {
      for (final field in fields) ...[
        field.path,
        for (final argument in field.arguments) argument.path,
        for (final read in field.reads) read.path,
      ],
    };
    final rewrite = LookupRewrite(
      fields: fields,
      contents: {
        for (final path in paths) path: await File(path).readAsString(),
      },
      config: localization.config,
      importUri: localization.importUri,
    );
    final projectPath = localization.projectPath;
    final config = localization.config;
    final arb = await StringLocalizer.readTemplate(
      projectPath,
      config,
      arb: _arb,
    );
    final keys = ArbKeys(arb);
    final result = rewrite.apply([
      ...localization.candidates,
      ...localization.rejected.keys,
    ], keys);
    final contents = await _formatter.formatAllOrKeep(result.contents);

    // The lookups compile only once the keys are generated
    final template = File(config.templatePathIn(projectPath));
    final original = await template.readAsString();
    await _generator.writeTemplate(projectPath, config, {
      ...arb,
      ...keys.added,
    });
    try {
      await _compiler.checkCompiles(contents, 'Passing lookups');
    } catch (_) {
      await template.writeAsString(original);
      await _generator.generateClasses(projectPath);
      rethrow;
    }
    for (final MapEntry(key: path, value: content) in contents.entries) {
      await File(path).writeAsString(content);
    }
    return StringRewrite(
      action: AppStrings.localized,
      rewritten: result.localized,
      changedFiles: contents.keys.toList(),
      skipped: const {},
    );
  }
}
