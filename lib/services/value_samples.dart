import 'package:fide/models/dart_imports.dart';
import 'package:fide/models/dart_string_literal.dart';
import 'package:fide/models/dart_type_text.dart';
import 'package:fide/services/preview_sampler.dart';
import 'package:fide/services/preview_type_resolver.dart';

/// Two samples of one type a test tells apart: the code of each, the type as
/// the test writes it, as some projects want every type written, and whether
/// they only equal themselves ([isSame]), so the test names the one
/// it looks for again.
typedef ValuePair = ({String first, String second, String type, bool isSame});

/// Picks values for the tests code writes: two of each type, as a test
/// giving the value the code already holds would pass whatever the code
/// does.
class ValueSamples {
  /// Creates the samples of code in the test file [_testPath], resolving
  /// types with [_resolver].
  ValueSamples(this._resolver, {required this._testPath});

  /// How the code of a constant starts.
  static const String _constant = 'const ';

  /// What the second of two texts starts with.
  static const String _other = 'other ';

  /// Two values of each type of the SDK that compare by value.
  static const Map<String, (String, String)> _values = {
    'int': ('1', '2'),
    'num': ('1', '2'),
    'double': ('1.5', '2.5'),
    'bool': ('true', 'false'),
    'DateTime': ('DateTime(2001)', 'DateTime(2002)'),
    'Duration': ('const Duration(seconds: 1)', 'const Duration(seconds: 2)'),
    'Offset': ('const Offset(1, 2)', 'const Offset(3, 4)'),
    'Size': ('const Size(1, 2)', 'const Size(3, 4)'),
    'Rect': (
      'const Rect.fromLTWH(1, 2, 3, 4)',
      'const Rect.fromLTWH(5, 6, 7, 8)',
    ),
    'Color': ('const Color(0xFF112233)', 'const Color(0xFF445566)'),
    'FontWeight': ('FontWeight.w100', 'FontWeight.w900'),
    'FontStyle': ('FontStyle.italic', 'FontStyle.normal'),
    'TextAlign': ('TextAlign.right', 'TextAlign.center'),
  };

  /// The types whose samples are texts naming the value.
  static const Set<String> _texts = {'String', 'Object'};

  /// The types of `dart:ui` that only equal themselves, by how a test
  /// makes one. `Image` is also a widget, so it needs its import's prefix.
  static const Map<String, String> _objects = {
    'Path': 'Path()',
    'Image': 'await createTestImage(cache: false)',
  };

  static const String _image = 'Image';

  /// How a test writes the type [_image], as Flutter's libraries leave it
  /// out.
  static const String _uiImage = 'ui.Image';

  /// The directive importing [_uiImage].
  static const String _uiDirective = "import 'dart:ui' as ui;";

  /// The directive importing the types drawing takes.
  static const String _paintingDirective =
      "import 'package:flutter/painting.dart';";

  /// The types above that `dart:core` holds.
  static const Set<String> _core = {
    'int',
    'num',
    'double',
    'bool',
    'DateTime',
    'Duration',
  };

  /// The brackets of each collection.
  static const Map<String, (String, String)> _collections = {
    'List': ('[', ']'),
    'Set': ('{', '}'),
  };

  final PreviewTypeResolver _resolver;

  final String _testPath;

  /// The directives importing what the samples use.
  final Set<String> imports = {};

  /// Two values of the type written [text] in the library at [library],
  /// for the value [name]; null when none can be picked.
  ValuePair? pairOf(
    String text, {
    required String name,
    required String library,
  }) {
    final type = DartTypeText.parse(text);
    if (type.isFunction) return null;
    final symbol = _resolver.resolve(
      type.name,
      library: library,
      prefix: type.prefix,
    );
    if (symbol != null) {
      final sample = _declared(type.name, name: name, library: library);
      if (sample == null) return null;
      if (symbol.scan.enumFirstValues.containsKey(type.name)) {
        return (
          first: '${type.name}.values.first',
          second: '${type.name}.values.last',
          type: type.name,
          isSame: false,
        );
      }
      // Two equal constants are one object
      return sample.startsWith(_constant)
          ? null
          : (first: sample, second: sample, type: type.name, isSame: true);
    }
    if (_values[type.name] case (final first, final second)) {
      if (!_core.contains(type.name)) imports.add(_paintingDirective);
      return (first: first, second: second, type: type.name, isSame: false);
    }
    if (_texts.contains(type.name)) {
      return (
        first: DartStringLiteral.quote(name),
        second: DartStringLiteral.quote('$_other$name'),
        type: type.name,
        isSame: false,
      );
    }
    if (_collections[type.name] case (final open, final close)) {
      final element = type.arguments.firstOrNull;
      final pair = element == null
          ? null
          : pairOf(element, name: name, library: library);
      if (pair == null || pair.isSame) return null;
      return (
        first: '<${pair.type}>$open${pair.first}$close',
        second: '<${pair.type}>$open${pair.second}$close',
        type: '${type.name}<${pair.type}>',
        isSame: false,
      );
    }
    final object = _objects[type.name];
    final isImage = type.name == _image;
    if (object == null || (isImage && type.prefix == null)) return null;
    imports.add(isImage ? _uiDirective : _paintingDirective);
    return (
      first: object,
      second: object,
      type: isImage ? _uiImage : type.name,
      isSame: true,
    );
  }

  /// The code building one of the project's type [type], seen by the
  /// library at [library], its imports kept; null when none can be.
  String? _declared(
    String type, {
    required String name,
    required String library,
  }) {
    final sampler = PreviewSampler(_resolver, target: _testPath);
    final code = sampler.sampleOf(type, name: name, library: library);
    if (code != null) {
      // What the sampler takes for seen in an app's file
      if (code.contains('(')) imports.add(_paintingDirective);
      for (final uri in sampler.imports) {
        imports.add(importDirective(uri));
      }
    }
    return code;
  }
}
