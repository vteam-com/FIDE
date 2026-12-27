import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/code_taxonomy.dart';
import 'package:fide/models/dart_type_text.dart';
import 'package:fide/models/preview_scan.dart';
import 'package:fide/models/text_case.dart';
import 'package:fide/models/unique_name.dart';
import 'package:fide/services/preview_scopes.dart';
import 'package:fide/services/preview_type_resolver.dart';

/// A sample argument: its [code], whether it is a constant, and whether
/// it needs the `const` keyword outside a constant context.
typedef PreviewSample = ({String code, bool isConst, bool needsConst});

/// Builds a widget for a preview with a sample value for each argument its
/// constructor requires, picked from the argument's type alone, without
/// AI: text from its name, the first value of an enum, an empty callback,
/// a `Text` naming the parameter for a widget (sized to its content,
/// where a `Placeholder` takes 400 pixels a `Row` or a list tile can't
/// fit), and the classes of the project and its packages, built the same
/// way.
///
/// One sampler builds one widget: it gathers the [imports] its samples
/// need and names the type it couldn't build ([missing]).
class PreviewSampler {
  /// Creates the sampler of a widget of the file at [target], resolving
  /// types with [_resolver].
  PreviewSampler(this._resolver, {required this.target});

  /// Deepest a sample nests types, such as a model holding a list of
  /// models.
  static const int _maxDepth = 8;

  /// The library declaring Material's `Colors` and `Icons`.
  static const String _materialImport = 'package:flutter/material.dart';

  static const String _dynamic = 'dynamic';

  /// The type parameter of the callback types of [_callbacks].
  static final RegExp _typeParameter = wholeIdentifier('T');

  /// The Flutter callback types, as the function types they name.
  static const Map<String, String> _callbacks = {
    'VoidCallback': 'void Function()',
    'GestureTapCallback': 'void Function()',
    'GestureLongPressCallback': 'void Function()',
    'GestureTapCancelCallback': 'void Function()',
    'AsyncCallback': 'Future<void> Function()',
    'ValueChanged': 'void Function(T value)',
    'ValueSetter': 'void Function(T value)',
    'ValueGetter': 'T Function()',
    'AsyncValueSetter': 'Future<void> Function(T value)',
    'AsyncValueGetter': 'Future<T> Function()',
    CodeTaxonomy.widgetBuilder: 'Widget Function(BuildContext context)',
    CodeTaxonomy.indexedWidgetBuilder:
        'Widget Function(BuildContext context, int index)',
    CodeTaxonomy.transitionBuilder:
        'Widget Function(BuildContext context, Widget? child)',
  };

  /// The SDK types sampled by a constant, written without `const`.
  static const Map<String, String> _constants = {
    'int': '1',
    'num': '1',
    'double': '1.0',
    'bool': 'true',
    'EdgeInsets': 'EdgeInsets.zero',
    'EdgeInsetsGeometry': 'EdgeInsets.zero',
    'Alignment': 'Alignment.center',
    'AlignmentGeometry': 'Alignment.center',
    'BorderRadius': 'BorderRadius.zero',
    'BorderRadiusGeometry': 'BorderRadius.zero',
    'Offset': 'Offset.zero',
  };

  /// The SDK types sampled by a constant needing `const` outside a
  /// constant context.
  static const Map<String, String> _constructeds = {
    CodeTaxonomy.objectClass: 'Object()',
    'Map': '{}',
    'Duration': 'Duration(seconds: 1)',
    CodeTaxonomy.sizeClass: 'Size(100, 100)',
    'TextStyle': 'TextStyle()',
    'Stream': 'Stream.empty()',
  };

  /// The SDK types sampled by a value that is no constant.
  static const Map<String, String> _values = {
    DartTypeText.function: '() {}',
    'DateTime': 'DateTime.now()',
    'Uri': "Uri.parse('https://example.com')",
    CodeTaxonomy.listenable: 'ChangeNotifier()',
    CodeTaxonomy.changeNotifier: 'ChangeNotifier()',
    'TextEditingController': 'TextEditingController()',
    'ScrollController': 'ScrollController()',
    'PageController': 'PageController()',
    'FocusNode': 'FocusNode()',
  };

  static const PreviewSample _null = (
    code: 'null',
    isConst: true,
    needsConst: false,
  );

  final PreviewTypeResolver _resolver;

  /// The file the samples are written in.
  final String target;

  /// The URIs of the libraries the samples use that [target] doesn't
  /// import.
  final Set<String> imports = {};

  /// The first type no sample could be picked for; null while every one
  /// could.
  String? missing;

  /// The classes being built, to stop at a class requiring itself.
  final Set<String> _building = {};

  /// The call building [widget], a class of [target], with a sample for
  /// each argument it requires; null when one of them can't be picked.
  String? build(PreviewClass widget) {
    final sample = _construct(widget, (
      name: widget.name,
      path: target,
      scan: _resolver.scanOf(target),
      library: target,
      import: target,
    ), depth: 0);
    return sample == null ? null : _withConst(sample);
  }

  /// A sample of the type written [type] in the library at [library], for
  /// the value [name], as [target] writes it; null when none can be picked.
  String? sampleOf(
    String type, {
    required String name,
    required String library,
  }) {
    final sample = _sample(type, name: name, library: library, depth: 0);
    return sample == null ? null : _withConst(sample);
  }

  /// The call building [scope] above the widget [child] builds, such as
  /// `Scope<AppModel>(model: AppModel(), child: child)`; null unless each
  /// other argument it requires is an object of a class built without
  /// arguments, as a sample made of made-up values would mislead the
  /// widgets reading it.
  String? scope(PreviewScope scope, {required String child}) {
    final bound = <String, PreviewSymbol>{};
    final parameters = scope.type.typeParameters;
    for (final (i, text) in scope.typeArguments.indexed) {
      final argument = DartTypeText.parse(text);
      final symbol = argument.prefix == null && argument.arguments.isEmpty
          ? _resolver.resolve(argument.name, library: scope.library)
          : null;
      if (symbol == null) return null;
      bound[parameters[i]] = symbol;
    }
    for (final parameter in scope.type.requiredParameters) {
      if (parameter.name == CodeTaxonomy.childArgument) continue;
      final type = parameter.type ?? '';
      final symbol =
          bound[type] ?? _resolver.resolve(type, library: scope.symbol.library);
      final built = symbol?.scan.classNamed(symbol.name);
      if (built == null ||
          !built.isConstructible ||
          built.requiredParameters.isNotEmpty) {
        return null;
      }
    }
    if (!bound.values.every(_use)) return null;
    final sample = _construct(
      scope.type,
      scope.symbol,
      depth: 0,
      typeArguments: bound,
      child: _value(child),
    );
    return sample == null ? null : _withConst(sample);
  }

  /// The call building [type], declared as [symbol], with a sample for
  /// each argument it requires; null when one of them can't be picked.
  ///
  /// A parameter typed with one of the class's type parameters takes a
  /// sample of the type [typeArguments] binds it to, and the call names
  /// them; a `child` parameter takes [child] when given.
  PreviewSample? _construct(
    PreviewClass type,
    PreviewSymbol symbol, {
    required int depth,
    Map<String, PreviewSymbol> typeArguments = const {},
    PreviewSample? child,
  }) {
    final key = '${symbol.path}#${type.name}';
    if (!_building.add(key)) return _miss(type.name);
    try {
      final positional = <PreviewSample>[];
      final named = <(String, PreviewSample)>[];
      for (final parameter in type.requiredParameters) {
        final parameterType = parameter.type;
        final bound = typeArguments[parameterType];
        final sample =
            child != null && parameter.name == CodeTaxonomy.childArgument
            ? child
            : bound != null
            ? _declared(bound, name: parameter.name, depth: depth + 1)
            : parameterType == null
            ? _miss(parameter.name)
            : _sample(
                parameterType,
                name: parameter.name,
                library: symbol.library,
                depth: depth + 1,
              );
        if (sample == null) return null;
        if (parameter.isNamed) {
          named.add((parameter.name, sample));
        } else {
          positional.add(sample);
        }
      }
      if (!_use(symbol)) return null;
      final isConst =
          type.isConstConstructor &&
          [
            ...positional,
            for (final (_, sample) in named) sample,
          ].every((sample) => sample.isConst);
      final arguments = [
        for (final sample in positional) _inside(sample, isConst: isConst),
        for (final (name, sample) in named)
          '$name: ${_inside(sample, isConst: isConst)}',
      ].join(', ');
      final call = typeArguments.isEmpty
          ? type.constructorCall
          : type.constructorCall.replaceFirst(
              type.name,
              '${type.name}<${typeArguments.values.map((t) => t.name).join(', ')}>',
            );
      return (code: '$call($arguments)', isConst: isConst, needsConst: isConst);
    } finally {
      _building.remove(key);
    }
  }

  /// A sample of the type written [text] in the library at [library], for
  /// the parameter [name]; null when none can be picked.
  PreviewSample? _sample(
    String text, {
    required String name,
    required String library,
    required int depth,
  }) {
    if (depth > _maxDepth) return _miss(text);
    final type = DartTypeText.parse(text);
    if (type.isNullable) return _null;
    if (type.isFunction) {
      return _callback(type, name: name, library: library, depth: depth);
    }
    final symbol = _resolver.resolve(
      type.name,
      library: library,
      prefix: type.prefix,
    );
    if (symbol != null) return _declared(symbol, name: name, depth: depth);
    final callback = _callbacks[type.name];
    if (callback != null) {
      final argument = type.arguments.firstOrNull ?? _dynamic;
      return _sample(
        callback.replaceAll(_typeParameter, argument),
        name: name,
        library: library,
        depth: depth + 1,
      );
    }
    return _builtIn(type, name: name, library: library, depth: depth) ??
        _miss(text);
  }

  /// A sample of the type [symbol]: an enum's first value, a sample of the
  /// type an alias names, or a class built with samples.
  PreviewSample? _declared(
    PreviewSymbol symbol, {
    required String name,
    required int depth,
  }) {
    final scan = symbol.scan;
    final value = scan.enumFirstValues[symbol.name];
    if (value != null) return _use(symbol) ? _constant(value) : null;
    final alias = scan.typedefs[symbol.name];
    if (alias != null) {
      return _sample(
        alias,
        name: name,
        library: symbol.library,
        depth: depth + 1,
      );
    }
    final type = scan.classNamed(symbol.name);
    if (type != null && type.isConstructible) {
      return _construct(type, symbol, depth: depth);
    }
    // An abstract class: one of the project's that code can build
    final implementation = _resolver.implementationOf(symbol.name);
    final built = implementation?.scan.classNamed(implementation.name);
    if (implementation == null || built == null) return _miss(symbol.name);
    return _construct(built, implementation, depth: depth);
  }

  /// A sample of a type of the SDK; null for one it has none for.
  PreviewSample? _builtIn(
    DartTypeText type, {
    required String name,
    required String library,
    required int depth,
  }) {
    PreviewSample? wrap(String call, {bool isConstConstructor = false}) =>
        _wrapping(
          call,
          type,
          isConstConstructor: isConstConstructor,
          name: name,
          library: library,
          depth: depth,
        );
    PreviewSample collection(String open, String close) => _collection(
      open,
      close,
      type,
      name: name,
      library: library,
      depth: depth,
    );
    final plain = _plainSample(type.name);
    if (plain != null) return plain;
    return switch (type.name) {
      'String' => _constant("'${_words(name)}'"),
      _dynamic || CodeTaxonomy.voidType => _null,
      CodeTaxonomy.widgetClass => _constructed("Text('${_words(name)}')"),
      'List' || 'Iterable' => collection('[', ']'),
      'Set' => collection('{', '}'),
      CodeTaxonomy.colorClass =>
        _sees('Colors')
            ? _constant('Colors.blue')
            : _constructed('Color(0xFF2196F3)'),
      'IconData' => _withMaterial(AppStrings.icons, _constant('Icons.star')),
      'Future' => wrap('Future.value'),
      'FutureOr' => _sample(
        type.arguments.firstOrNull ?? _dynamic,
        name: name,
        library: library,
        depth: depth + 1,
      ),
      CodeTaxonomy.valueNotifier ||
      CodeTaxonomy.valueListenable => wrap(CodeTaxonomy.valueNotifier),
      'Animation' => wrap('AlwaysStoppedAnimation', isConstConstructor: true),
      _ => null,
    };
  }

  /// The sample of the SDK type [typeName] that is the same code whatever
  /// the parameter and the file: from [_constants], [_constructeds] or
  /// [_values]; null for the others.
  static PreviewSample? _plainSample(String typeName) {
    final constant = _constants[typeName];
    if (constant != null) return _constant(constant);
    final constructed = _constructeds[typeName];
    if (constructed != null) return _constructed(constructed);
    final value = _values[typeName];
    return value == null ? null : _value(value);
  }

  /// A callback of the function [type]: empty when it returns nothing,
  /// else returning a sample.
  PreviewSample? _callback(
    DartTypeText type, {
    required String name,
    required String library,
    required int depth,
  }) {
    final parameters = [for (var i = 1; i <= type.parameterCount; i++) '_' * i]
        .join(', ');
    final returned = type.returnType ?? '';
    final result = DartTypeText.parse(returned);
    if (_returnsNothing(result)) return _value('($parameters) {}');
    final awaited = result.arguments.firstOrNull;
    if (result.name == 'Future' &&
        (awaited == null || _returnsNothing(DartTypeText.parse(awaited)))) {
      return _value('($parameters) async {}');
    }
    final value = _sample(
      returned,
      name: name,
      library: library,
      depth: depth + 1,
    );
    if (value == null) return null;
    return _value('($parameters) => ${_withConst(value)}');
  }

  /// A list or set of the collection [type]: one sample of its element
  /// type when it has one, else empty.
  PreviewSample _collection(
    String open,
    String close,
    DartTypeText type, {
    required String name,
    required String library,
    required int depth,
  }) {
    final element = type.arguments.firstOrNull;
    final missed = missing;
    final imported = {...imports};
    final sample = element == null
        ? null
        : _sample(element, name: name, library: library, depth: depth + 1);
    if (sample == null) {
      // An empty collection needs no element: forget the attempt
      missing = missed;
      imports
        ..clear()
        ..addAll(imported);
      return _constructed('$open$close');
    }
    final isConst = sample.isConst;
    return (
      code: '$open${_inside(sample, isConst: isConst)}$close',
      isConst: isConst,
      needsConst: isConst,
    );
  }

  /// A call of [call] with a sample of [type]'s type argument, such as
  /// `ValueNotifier(1)` for `ValueNotifier<int>`.
  PreviewSample? _wrapping(
    String call,
    DartTypeText type, {
    required bool isConstConstructor,
    required String name,
    required String library,
    required int depth,
  }) {
    final sample = _sample(
      type.arguments.firstOrNull ?? _dynamic,
      name: name,
      library: library,
      depth: depth + 1,
    );
    if (sample == null) return null;
    final isConst = isConstConstructor && sample.isConst;
    return (
      code: '$call(${_inside(sample, isConst: isConst)})',
      isConst: isConst,
      needsConst: isConst,
    );
  }

  /// Whether [target]'s code can name [symbol]: it sees it, or importing
  /// the library declaring it adds it without clashing with another type
  /// of its name.
  bool _use(PreviewSymbol symbol) {
    final seen = _resolver.resolve(symbol.name, library: target);
    if (seen == null) {
      imports.add(_resolver.importUri(symbol.import, from: target));
      return true;
    }
    if (seen.path == symbol.path) return true;
    _miss(symbol.name);
    return false;
  }

  /// Whether [target] sees Material's class [name], from Flutter or a
  /// package declaring it.
  bool _sees(String name) =>
      _resolver.importsSdk(target, _materialImport) ||
      _resolver.resolve(name, library: target) != null;

  /// [sample], which uses Material's class [name], importing Material
  /// when [target] doesn't see it.
  PreviewSample _withMaterial(String name, PreviewSample sample) {
    if (!_sees(name)) imports.add(_materialImport);
    return sample;
  }

  /// Records [type] as the one no sample could be picked for, unless an
  /// earlier one was; returns null, for the sample.
  PreviewSample? _miss(String type) {
    missing ??= type;
    return null;
  }

  /// Whether a function returning [type] returns nothing.
  static bool _returnsNothing(DartTypeText type) =>
      type.name.isEmpty ||
      type.name == CodeTaxonomy.voidType ||
      type.name == _dynamic;

  /// [sample]'s code, with `const` when it needs it.
  static String _withConst(PreviewSample sample) =>
      sample.needsConst ? 'const ${sample.code}' : sample.code;

  /// [sample]'s code as an argument of a call that [isConst] or not.
  static String _inside(PreviewSample sample, {required bool isConst}) =>
      isConst ? sample.code : _withConst(sample);

  /// [name], such as `subtitleText`, as words: `Subtitle text`.
  static String _words(String name) {
    final words = name
        .replaceAllMapped(RegExp('[A-Z]'), (m) => ' ${m[0]!.toLowerCase()}')
        .trim();
    return words.isEmpty ? name : words.capitalized;
  }

  static PreviewSample _constant(String code) =>
      (code: code, isConst: true, needsConst: false);

  static PreviewSample _constructed(String code) =>
      (code: code, isConst: true, needsConst: true);

  static PreviewSample _value(String code) =>
      (code: code, isConst: false, needsConst: false);
}
