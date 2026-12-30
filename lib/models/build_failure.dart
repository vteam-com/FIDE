import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/flutter_platform.dart';
import 'package:flutter/foundation.dart';

part 'build_failure.build_failure_cause.dart';

/// A failed build's error output, read by code: its error [lines] without
/// the noise around them (the Flutter tool's own stack trace, xcodebuild's
/// diagnostics of itself, warnings and notes), paths relative to the
/// project; whether they lie in Dart code or in a [platform]'s project;
/// and their [cause] when code knows it, one no code change fixes, such as
/// a signing profile Xcode must renew ([BuildFailureCause]).
///
/// A local model handed the raw output of fCards' macOS build, signing
/// error, 18 lines of the tool's stack trace and warnings about a
/// framework's symlink, could not tell what failed.
class BuildFailure {
  const BuildFailure._(
    this.lines, {
    required this.isInDart,
    this.cause,
    this.platform,
  });

  /// Reads [errors], a failed build's error output; paths under
  /// [projectPath], when given, are made relative to it.
  factory BuildFailure.read(String errors, {String? projectPath}) {
    final prefix = projectPath == null ? null : '$projectPath/';
    final all = [
      for (final line in errors.split('\n'))
        if (line.trim().isNotEmpty && !_isToolNoise(line))
          prefix == null ? line : line.replaceAll(prefix, ''),
    ];
    final major = [
      for (final line in all)
        if (!_minor.hasMatch(line)) line,
    ];
    // Only warnings left, they are what there is to read
    final lines = {...major.isEmpty ? all : major}.toList();
    final inDart = lines.any(_dartLocation.hasMatch);
    return BuildFailure._(
      List.unmodifiable(lines),
      isInDart: inDart,
      cause: BuildFailureCause.of(lines),
      platform: inDart ? null : _platformOf(lines),
    );
  }

  /// A frame of the Flutter tool's own stack trace, printed when it exits
  /// on a failed build: `#1 buildMacOS (package:flutter_tools/…)`.
  static final RegExp _toolFrame = RegExp(
    r'^#\d+\s+.*\((package:flutter_tools/|dart:)',
  );

  /// Where the Flutter tool's stack trace awaited.
  static const String _asyncGap = '<asynchronous suspension>';

  /// A line a tool logs about itself, timestamp first, such as
  /// xcodebuild's `2026-12-23 20:32:53.647 xcodebuild[15322:33789000]
  /// [MT] IDESchemeActionsInvocationRecord: …`.
  static final RegExp _toolLog = RegExp(
    r'^\d{4}-\d{2}-\d{2} [\d:.]+ \w+\[\d+:\d+\]',
  );

  /// A warning or a note, which doesn't fail a build.
  static final RegExp _minor = RegExp(
    r'^\s*(warning|note): |: (warning|note): ',
    caseSensitive: false,
  );

  /// A Dart file's line, as a compile error or `dart analyze` names it.
  static final RegExp _dartLocation = RegExp(r'\.dart:\d+');

  /// A platform's project folder at the start of a path, after the
  /// project's own path is taken off: `macos/Runner.xcodeproj: error: …`.
  static final RegExp _platformFolder = RegExp(
    r'(?:^|[\s/"])(android|ios|macos|linux|windows)/',
  );

  /// How long a step took, told differently by each build: the `1m 4s` of
  /// Gradle's `BUILD FAILED in 1m 4s`.
  static final RegExp _duration = RegExp(r'(\b\d+(\.\d+)?\s?(ms|s|m|h)\b\s*)+');

  /// How an error line reads, whatever its case.
  static final RegExp _error = RegExp('error', caseSensitive: false);

  /// The error lines kept, in the order they came, each once.
  final List<String> lines;

  /// Whether an error line names a line of a Dart file, so the code is
  /// what fails.
  final bool isInDart;

  /// What failed the build, when code knows it.
  final BuildFailureCause? cause;

  /// The platform whose project the errors come from, when none lies in
  /// Dart code and an error line names the platform's folder.
  final FlutterPlatform? platform;

  /// The error [lines], one per line.
  String get errors => lines.join('\n');

  /// What the model reads of the failure: [whereNote], then the [errors].
  String get forModel => '$whereNote$errors';

  /// Whether no error line is left: no build failed, or nothing but the
  /// tool's noise was written.
  bool get isEmpty => lines.isEmpty;

  /// Whether it fails with the errors of [other], in any order, whatever
  /// time each build took and whether read raw or as [forModel] words it.
  bool failsAs(BuildFailure other) =>
      setEquals(_comparedLines, other._comparedLines);

  /// The [lines] as [failsAs] compares them.
  Set<String> get _comparedLines {
    final note = whereNote.trim();
    return {
      for (final line in lines)
        if (line != note) line.replaceAll(_duration, ''),
    };
  }

  /// Whether code fixes the build's [cause] on [platform], as the
  /// console's fix button does, with no AI.
  bool isFixedByCodeOn(FlutterPlatform? platform) =>
      platform != null && (cause?.fixesOn(platform) ?? false);

  /// What the AI is told about where the errors lie, before the user's
  /// notes: the platform project they come from, as no Dart file shows
  /// them; empty when they lie in Dart code or the platform is unknown.
  String get whereNote => switch (platform) {
    final platform? => AiStrings.aiBuildErrorsIn(platform.name),
    null => '',
  };

  @override
  int get hashCode => errors.hashCode;

  @override
  bool operator ==(Object other) =>
      other is BuildFailure && other.errors == errors;

  /// Whether [line] is the Flutter tool talking about itself, never the
  /// build's error.
  static bool _isToolNoise(String line) =>
      _toolFrame.hasMatch(line) ||
      line.trim() == _asyncGap ||
      _toolLog.hasMatch(line);

  /// The platform whose folder an error line of [lines] names first.
  static FlutterPlatform? _platformOf(List<String> lines) {
    for (final line in lines) {
      if (!_error.hasMatch(line)) continue;
      final folder = _platformFolder.firstMatch(line)?.group(1);
      if (folder != null) return FlutterPlatform.fromId(folder);
    }
    return null;
  }
}
