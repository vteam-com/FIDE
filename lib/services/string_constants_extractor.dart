import 'dart:io';

import 'package:fcheck/fcheck.dart' as fcheck;
import 'package:fide/constants/data_keys.dart';
import 'package:fide/models/constants_class.dart';
import 'package:fide/models/constants_plan.dart';
import 'package:fide/models/dart_imports.dart';
import 'package:fide/models/dart_string_literal.dart';
import 'package:fide/models/hardcoded_string.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/string_rewrite.dart';
import 'package:fide/models/text_edit.dart';
import 'package:fide/models/unique_name.dart';
import 'package:fide/services/code_formatter.dart';
import 'package:fide/services/file_content_reader.dart';
import 'package:fide/services/hardcoded_string_finder.dart';
import 'package:fide/services/project_config_reader.dart';
import 'package:path/path.dart' as p;

/// Makes hardcoded strings that are data, such as Firestore collection and
/// field names, named constants in one class without AI: [plan] lists the
/// strings that can move, and [apply] declares the ones the user picked as
/// `static const String` fields, one per value, and refers to them.
///
/// fCheck does not report strings declared `const`, so the moved strings
/// stop counting as hardcoded.
class StringConstantsExtractor {
  /// Creates an extractor formatting through [_formatter] and reading the
  /// package name with [_config].
  const StringConstantsExtractor(this._formatter, this._config);

  /// Reason for strings with interpolations, which cannot be constant.
  static const String interpolated = 'with interpolations';

  /// Reason for strings left out by a plan's `only`.
  static const String notPicked = 'not picked';

  /// A constant [_declare] writes, with its `name` and quoted `value`.
  static final RegExp _declaration = RegExp(
    r"static const String (?<name>\w+) = '(?<value>(?:[^'\\]|\\.)*)';",
  );

  final CodeFormatter _formatter;

  final ProjectConfigReader _config;

  /// The strings [metrics] found in the project at [projectPath] that can
  /// become constants of [into], for the user to pick from; with [only],
  /// just the strings it keeps.
  Future<ConstantsPlan> plan(
    String projectPath,
    fcheck.ProjectMetrics metrics, {
    ConstantsClass into = ConstantsClass.dataKeys,
    bool Function(HardcodedString string)? only,
  }) async {
    final paths = ProjectPaths(projectPath);
    final packageName = await _config.requirePackageName(projectPath);
    final found = await HardcodedStringFinder.find(
      metrics,
      // A part file's constants are imported by its library
      inPartFiles: true,
      reject: (string) => string.site.interpolations.isNotEmpty
          ? interpolated
          : only == null || only(string)
          ? null
          : notPicked,
    );
    return ConstantsPlan(
      className: into.name,
      constantsClass: into,
      constantsPath: p.join(paths.libDir, into.fileInLib),
      importUri: packageUriOf(packageName, into.fileInLib),
      candidates: found.candidates,
      rejected: found.rejected,
      skipped: found.skipped,
    );
  }

  /// Declares a constant for each value of the [selected] strings of
  /// [plan], reusing ones already declared, and replaces the strings with
  /// references to them.
  Future<StringRewrite> apply(
    ConstantsPlan plan,
    Iterable<HardcodedString> selected,
  ) => applyAll([(plan: plan, selected: selected)]);

  /// [apply] for each of [picks] at once, planned from the same files, so
  /// one pass rewrites every file, each string into its plan's class.
  Future<StringRewrite> applyAll(
    List<({ConstantsPlan plan, Iterable<HardcodedString> selected})> picks,
  ) async {
    final skipped = <String, int>{};
    final namers = <_Namer>[];
    final byFile = await _pick(picks, namers, skipped);
    var rewritten = 0;
    final contents = <String, String>{};
    // The plans whose import each file needs: a part's go to its library
    final importsByFile = <String, Set<ConstantsPlan>>{};
    for (final MapEntry(key: path, value: strings) in byFile.entries) {
      final original = await File(path).readAsString();
      final library = HardcodedStringFinder.libraryOf(path, original);
      final kept = _stillThere(strings, original, library, skipped);
      if (library == null || kept.isEmpty) continue;
      contents[path] = _rewritten(original, kept);
      (importsByFile[library] ??= {}).addAll([
        for (final (_, namer) in kept) namer.plan,
      ]);
      rewritten += kept.length;
    }
    await _addImports(contents, importsByFile);
    final changedFiles = await _write(contents, namers);
    // Once for all files, rather than a formatter run per file
    await _formatter.formatFiles(changedFiles);
    return StringRewrite(
      action: 'Made constants of',
      rewritten: rewritten,
      changedFiles: changedFiles,
      skipped: skipped,
    );
  }

  /// The strings [picks] select, by file, each with the [_Namer] of its
  /// plan, adding each plan's namer to [namers] and counting the strings
  /// left out in [skipped].
  Future<Map<String, List<(HardcodedString, _Namer)>>> _pick(
    List<({ConstantsPlan plan, Iterable<HardcodedString> selected})> picks,
    List<_Namer> namers,
    Map<String, int> skipped,
  ) async {
    final byFile = <String, List<(HardcodedString, _Namer)>>{};
    for (final (:plan, :selected) in picks) {
      final namer = _Namer(
        plan,
        await _config.readIfExists(plan.constantsPath),
      );
      namers.add(namer);
      final picked = HardcodedStringFinder.selection(
        plan.candidates,
        plan.skipped,
        selected,
      );
      for (final MapEntry(:key, :value) in picked.skipped.entries) {
        HardcodedStringFinder.count(skipped, key, value);
      }
      for (final MapEntry(key: path, value: strings) in picked.byFile.entries) {
        (byFile[path] ??= []).addAll([
          for (final string in strings) (string, namer),
        ]);
      }
    }
    return byFile;
  }

  /// The [strings] still at their place in [original], a file of
  /// [library] (null for a part file, whose strings all stay), counting
  /// the others in [skipped] by reason.
  static List<(HardcodedString, _Namer)> _stillThere(
    List<(HardcodedString, _Namer)> strings,
    String original,
    String? library,
    Map<String, int> skipped,
  ) {
    final kept = <(HardcodedString, _Namer)>[];
    for (final entry in strings) {
      final reason = library == null
          ? HardcodedStringFinder.partFile
          : HardcodedStringFinder.isStringAt(original, entry.$1.site)
          ? null
          : HardcodedStringFinder.changedFile;
      if (reason == null) {
        kept.add(entry);
      } else {
        HardcodedStringFinder.count(skipped, reason);
      }
    }
    return kept;
  }

  /// [original] with each of [kept] replaced by a reference to its
  /// constant.
  static String _rewritten(
    String original,
    List<(HardcodedString, _Namer)> kept,
  ) {
    // Named from the end of the file, so the names are the same each run
    kept.sort((a, b) => b.$1.site.offset - a.$1.site.offset);
    return TextEdit.applyAll(original, [
      for (final (string, namer) in kept)
        TextEdit(
          string.site.offset,
          string.site.length,
          namer.referenceTo(string),
        ),
    ]);
  }

  /// Adds to [contents] each file of [importsByFile] with the imports of
  /// its plans' classes, reading the files not rewritten from disk.
  static Future<void> _addImports(
    Map<String, String> contents,
    Map<String, Set<ConstantsPlan>> importsByFile,
  ) async {
    for (final MapEntry(key: path, value: plans) in importsByFile.entries) {
      var content = contents[path] ?? await File(path).readAsString();
      for (final plan in plans) {
        content = withImport(
          content,
          plan.importUri,
          isImported: (uri) =>
              p.url.basename(uri) == p.basename(plan.constantsClass.fileInLib),
        );
      }
      contents[path] = content;
    }
  }

  /// Writes [contents] and each of [namers]' constants files that gained
  /// a constant; the paths written.
  static Future<List<String>> _write(
    Map<String, String> contents,
    List<_Namer> namers,
  ) async {
    final changedFiles = <String>[];
    for (final MapEntry(key: path, value: content) in contents.entries) {
      await File(path).writeAsString(content);
      changedFiles.add(path);
    }
    for (final namer in namers) {
      if (namer.added.isEmpty) continue;
      final plan = namer.plan;
      await const FileContentReader().write(
        plan.constantsPath,
        _declare(
          namer.existing,
          plan.className,
          plan.constantsClass,
          namer.added,
        ),
      );
      changedFiles.add(plan.constantsPath);
    }
    return changedFiles;
  }

  /// The constants file [existing] (a new one declaring [className], of
  /// [kind], when null) with a field for each value → name of [added], by
  /// name.
  static String _declare(
    String? existing,
    String className,
    ConstantsClass kind,
    Map<String, String> added,
  ) {
    final fields = [
      for (final MapEntry(key: value, value: name)
          in added.entries.toList()..sort((a, b) => a.value.compareTo(b.value)))
        "  /// The `${value.replaceAll('`', "'")}` ${kind.fieldNoun}.\n"
            '  static const String $name = ${DartStringLiteral.quote(value)};',
    ].join('\n\n');
    if (existing == null) {
      return '/// ${kind.doc}\nclass $className {\n  $className._();\n\n$fields\n}\n';
    }
    final end = existing.lastIndexOf('}');
    return '${existing.substring(0, end).trimRight()}\n\n$fields\n}\n';
  }
}

/// Names the constants of one [ConstantsPlan]'s class: a value already
/// declared in its [existing] file keeps its name, a new one gets a free
/// name, kept in [added].
class _Namer {
  _Namer(this.plan, this.existing) {
    for (final match in StringConstantsExtractor._declaration.allMatches(
      existing ?? '',
    )) {
      _nameByValue[DartStringLiteral.valueOf(
        match.namedGroup(DataKeys.value)!,
      )] = match.namedGroup(
        DataKeys.name,
      )!;
    }
    _names.addAll(_nameByValue.values);
  }

  /// The plan whose class this names.
  final ConstantsPlan plan;

  /// The class's file before the rewrite; null when there is none yet.
  final String? existing;

  /// The constants to declare, name by value.
  final Map<String, String> added = {};

  final Map<String, String> _nameByValue = {};

  final Set<String> _names = {};

  /// The code referring to [string]'s constant, such as `DataKeys.users`.
  String referenceTo(HardcodedString string) {
    final value = string.site.textParts.single;
    final name = _nameByValue[value] ??= added[value] = uniqueName(
      safeIdentifier(
        string.message.keyBase,
        suffix: 'Key',
        reserved: objectMembers,
      ),
      _names.contains,
    );
    _names.add(name);
    return '${plan.className}.$name';
  }
}
