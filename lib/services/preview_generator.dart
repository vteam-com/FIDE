import 'dart:isolate';

import 'package:fide/constants/code_taxonomy.dart';
import 'package:fide/models/dart_imports.dart';
import 'package:fide/models/preview_scan.dart';
import 'package:fide/models/text_case.dart';
import 'package:fide/models/unique_name.dart';
import 'package:fide/services/preview_sampler.dart';
import 'package:fide/services/preview_scanner.dart';
import 'package:fide/services/preview_scopes.dart';
import 'package:fide/services/preview_type_resolver.dart';

/// A widget [PreviewGenerator] couldn't preview, and the [type] of an
/// argument it requires that has no sample code can pick.
typedef PreviewSkip = ({String widget, String type});

/// What [PreviewGenerator.generate] did: the file's new content, the
/// preview functions it added, and the widgets it couldn't preview.
typedef PreviewGeneration = ({
  String content,
  List<String> added,
  List<PreviewSkip> skipped,
});

/// Writes a `@Preview` function for each widget of a file that has none,
/// by code alone, without AI: [PreviewSampler] picks each required
/// argument's sample from its type, building the project's own classes
/// and importing what they need.
///
/// When the file's widgets can read the scopes the app provides
/// ([PreviewScopes]), its previews get a `wrapper` providing them.
class PreviewGenerator {
  /// Creates the generator.
  const PreviewGenerator();

  /// The library declaring `Preview`.
  static const String previewImport = 'package:flutter/widget_previews.dart';

  /// The name of the wrapper function providing the app's scopes, made
  /// unique in its file.
  static const String _wrapperName = 'previewScopes';

  /// Where the wrapper's next scope goes, while it is written.
  static const String _hole = '\u0000';

  /// The indentation of the wrapper's scopes, one per line.
  static const String _indent = '    ';

  /// Adds the previews to the file at [path] of the project at
  /// [projectPath], whose content is [content], in a background isolate
  /// reading the libraries it imports and the project's other files.
  Future<PreviewGeneration> generateFile({
    required String projectPath,
    required String path,
    required String content,
  }) => Isolate.run(() async {
    final resolver = await PreviewTypeResolver.ofProjectLib(
      projectPath,
      contents: {path: content},
    );
    return const PreviewGenerator().generate(path, resolver);
  });

  /// Adds the previews to the file at [path], whose content and imported
  /// libraries [resolver] reads.
  PreviewGeneration generate(String path, PreviewTypeResolver resolver) {
    final content = resolver.contentOf(path);
    final scan = resolver.scanOf(path);
    final names = {...scan.topLevelNames};
    final imports = <String>{previewImport};
    final functions = <String>[];
    final added = <String>[];
    final skipped = <PreviewSkip>[];
    final widgets = scan.widgetsWithoutPreview;
    final wrapper = widgets.isEmpty
        ? null
        : scopesWrapper(path, resolver, imports);
    String? wrapperName;
    if (wrapper != null) {
      wrapperName = uniqueName(_wrapperName, names.contains);
      names.add(wrapperName);
    }
    for (final widget in widgets) {
      final call = callOf(
        widget,
        path,
        resolver,
        imports: imports,
        skipped: skipped,
      );
      if (call == null) continue;
      final name = _uniqueName(widget.name, names);
      names.add(name);
      added.add(name);
      functions.add(
        '/// A preview of [${widget.name}].\n'
        "@Preview(name: '${widget.name}'"
        '${wrapperName == null ? '' : ', wrapper: $wrapperName'})\n'
        'Widget $name() => $call;\n',
      );
    }
    if (functions.isEmpty) {
      return (content: content, added: added, skipped: skipped);
    }
    if (wrapper != null) {
      functions.add(
        '/// Provides the scopes the app provides to its widgets, which the\n'
        '/// previews of this file read.\n'
        'Widget $wrapperName(Widget ${CodeTaxonomy.childArgument}) =>$wrapper;\n',
      );
    }
    var withPreviews = '${content.trimRight()}\n\n${functions.join('\n')}';
    for (final uri in imports.toList()..sort()) {
      withPreviews = withImport(
        withPreviews,
        uri,
        isImported: (imported) => imported == uri,
      );
    }
    return (content: withPreviews, added: added, skipped: skipped);
  }

  /// The body of the wrapper providing the app's scopes around the
  /// widgets of the file at [path], previewed or tested, one scope per
  /// line, the widget being the wrapper's parameter `child`, adding the
  /// libraries it uses to [imports]; null when the file can't read any of
  /// them or code can't build one.
  static String? scopesWrapper(
    String path,
    PreviewTypeResolver resolver,
    Set<String> imports,
  ) {
    final reached = resolver.projectImportsOf(path);
    final scopes = [
      for (final scope in const PreviewScopes().of(resolver))
        if (reached.contains(scope.symbol.path)) scope,
    ];
    var code = _hole;
    for (final scope in scopes) {
      final sampler = PreviewSampler(resolver, target: path);
      final call = sampler.scope(scope, child: _hole);
      if (call == null) continue;
      imports.addAll(sampler.imports);
      code = code.replaceFirst(_hole, '\n$_indent$call');
    }
    if (code == _hole) return null;
    // No space left at the end of a line
    return code
        .replaceFirst(_hole, '\n$_indent${CodeTaxonomy.childArgument}')
        .replaceAll(' \n', '\n');
  }

  /// The call building [widget], of the file at [path], with a sample of
  /// each argument it requires, the URIs of the libraries they need added
  /// to [imports]; null when one has none, [skipped] then telling its type.
  static String? callOf(
    PreviewClass widget,
    String path,
    PreviewTypeResolver resolver, {
    required Set<String> imports,
    required List<PreviewSkip> skipped,
  }) {
    final sampler = PreviewSampler(resolver, target: path);
    final call = sampler.build(widget);
    if (call == null) {
      skipped.add((widget: widget.name, type: sampler.missing ?? ''));
    } else {
      imports.addAll(sampler.imports);
    }
    return call;
  }

  /// A preview function name for [className] not in [taken], such as
  /// `myWidgetPreview`.
  static String _uniqueName(String className, Set<String> taken) {
    final base = '${className.uncapitalized}${PreviewScanner.previewClass}';
    return uniqueName(base, taken.contains);
  }
}
