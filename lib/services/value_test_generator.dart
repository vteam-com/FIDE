import 'dart:isolate';

import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:fide/models/dart_imports.dart';
import 'package:fide/models/dart_parse.dart';
import 'package:fide/models/dart_string_literal.dart';
import 'package:fide/models/preview_scan.dart';
import 'package:fide/services/class_members.dart';
import 'package:fide/services/preview_type_resolver.dart';
import 'package:fide/services/project_config_reader.dart';
import 'package:fide/services/value_samples.dart';
import 'package:fide/services/value_shapes.dart';

/// Writes, without AI, the test of code that only hands values on, whose
/// right result its shape alone tells: a `copyWith` keeps what it isn't
/// given and takes what it is, a constructor's values come back, a getter
/// returns its constant, and a method or setter leaves its fields at what
/// it assigns.
///
/// It never runs code to record what it computes and expects that back,
/// which would hold a bug for right: any other code gets no test here.
class ValueTestGenerator {
  ValueTestGenerator._(
    this._resolver,
    this._symbol,
    String testPath, {
    required this._isNamed,
  }) : _samples = ValueSamples(_resolver, testPath: testPath),
       _members = ClassMembers(_resolver);

  /// How the code of a sample a test waits for starts.
  static const String _await = 'await ';

  /// Whether the tests' names start with the class's, as those of another
  /// class are beside them.
  final bool _isNamed;

  final ClassMembers _members;

  final PreviewTypeResolver _resolver;

  final ValueSamples _samples;

  /// The class tested.
  final PreviewSymbol _symbol;

  /// The test file's code running [gapLines], 1-based, of the file at
  /// [path] of the project at [projectPath], and those of [others] whose
  /// code only hands values on too, for the test file at [testPath]; null
  /// when the code of [gapLines] does more. Reads the project's files in a
  /// background isolate.
  static Future<String?> generateFor(
    String projectPath,
    String path, {
    required List<int> gapLines,
    required String testPath,
    List<int> others = const [],
  }) => Isolate.run(() async {
    final unit = parseDart(ProjectConfigReader.readIfExistsSync(path) ?? '')
        .unit;
    final asked = ValueShapes.memberAt(unit, gapLines);
    if (asked == null || !ValueShapes.isValueShaped(asked.member)) return null;
    final near = {
      for (final line in others)
        if (ValueShapes.memberAt(unit, [line]) case final found?
            when found != asked && ValueShapes.isValueShaped(found.member))
          found,
    };
    final resolver = await PreviewTypeResolver.ofProjectLib(projectPath);
    final library = switch (partOfUriIn(unit)) {
      final uri? => relativeFileOfUri(uri, from: path) ?? path,
      null => path,
    };
    final names = {
      for (final found in [asked, ...near]) nameOf(found.type)!,
    };
    final imports = <String>{};
    final tests = <String>[];
    for (final found in [asked, ...near]) {
      final symbol = resolver.resolve(nameOf(found.type)!, library: library);
      if (symbol == null) return null;
      final generator = ValueTestGenerator._(
        resolver,
        symbol,
        testPath,
        isNamed: names.length > 1,
      );
      final written = generator._testsOf(found.member);
      if (written == null && found == asked) return null;
      if (written == null) continue;
      tests.addAll(written);
      imports.addAll(generator._samples.imports);
    }
    return [...imports, 'void main() {', ...tests, '}'].join('\n');
  });

  /// The tests of [member]; null when they can't be written.
  List<String>? _testsOf(ClassMember member) => switch (member) {
    ConstructorDeclaration() => _constructorTest(member),
    MethodDeclaration(isGetter: true) => _getterTest(member),
    MethodDeclaration(:final name) when name.lexeme == ValueShapes.copyWith =>
      _copyWithTests(member),
    MethodDeclaration() => _assignmentTest(member),
    _ => null,
  };

  /// The tests of the `copyWith` [method]: given nothing it keeps every
  /// value, and it takes each one given.
  List<String>? _copyWithTests(MethodDeclaration method) {
    final arguments = switch (returnedBy(method.body)) {
      [MethodInvocation(target: null, :final methodName, :final argumentList)]
          when methodName.name == _symbol.name =>
        argumentList.arguments,
      _ => null,
    };
    if (arguments == null) return null;
    final given = {
      for (final parameter in method.parameters?.parameters ?? const [])
        ?parameter.name?.lexeme,
    };
    final kept = <String>[];
    final replaced = <String>[];
    for (final argument in arguments) {
      if (argument is! NamedArgument) return null;
      final name = argument.name.lexeme;
      switch (argument.argumentExpression) {
        case BinaryExpression(
              :final leftOperand,
              :final operator,
              :final rightOperand,
            )
            when operator.type == TokenType.QUESTION_QUESTION &&
                given.contains(name) &&
                leftOperand.toSource() == name &&
                ClassMembers.ownNameOf(rightOperand) == name:
          kept.add(name);
          replaced.add(name);
        case final value when ClassMembers.ownNameOf(value) == name:
          kept.add(name);
        default:
          return null;
      }
    }
    final readable = _members.readableOf(_symbol);
    final type = _symbol.scan.classNamed(_symbol.name);
    if (type == null || !kept.every(readable.containsKey)) return null;
    final pairs = _pairsOf(type, _symbol);
    if (pairs == null) return null;
    final original = _call(type, pairs, (pair) => pair.first);
    final others = {for (final name in replaced) name: ?pairs[name]};
    if (others.isEmpty) return null;
    return [
      _test('${ValueShapes.copyWith} keeps the values it is not given', [
        'final ${_symbol.name} original = $original;',
        'final ${_symbol.name} copy = original.${ValueShapes.copyWith}();',
        for (final name in kept)
          if (pairs.containsKey(name)) 'expect(copy.$name, original.$name);',
      ]),
      _test('${ValueShapes.copyWith} takes the values it is given', [
        for (final MapEntry(key: name, value: pair) in others.entries)
          if (pair.isSame) 'final ${pair.type} $name = ${pair.second};',
        'final ${_symbol.name} copy = $original.${ValueShapes.copyWith}(',
        for (final MapEntry(key: name, value: pair) in others.entries)
          '$name: ${pair.isSame ? name : pair.second},',
        ');',
        for (final MapEntry(key: name, value: pair) in others.entries)
          'expect(copy.$name, ${pair.isSame ? name : pair.second});',
      ]),
    ];
  }

  /// The test of [constructor]: each value it is given comes back. One of
  /// them is a loop's, as a constant constructor given constants alone runs
  /// at compile time, never measured.
  List<String>? _constructorTest(ConstructorDeclaration constructor) {
    final type = _symbol.scan.classNamed(_symbol.name);
    if (type == null ||
        !type.isConstructible ||
        type.constructorName != (constructor.name?.lexeme ?? '')) {
      return null;
    }
    final pairs = _pairsOf(type, _symbol);
    if (pairs == null) return null;
    final readable = _members.readableOf(_symbol);
    final checked = [
      for (final name in pairs.keys)
        if (readable.containsKey(name)) name,
    ];
    final looped = checked.where((name) => !pairs[name]!.isSame).firstOrNull;
    if (looped == null) return null;
    final (:first, :second, type: loopedType, isSame: _) = pairs[looped]!;
    final named = {
      for (final name in checked)
        if (name == looped || pairs[name]!.isSame) name,
    };
    String valueOf(String name) =>
        named.contains(name) ? name : pairs[name]!.first;
    return [
      _test('keeps the values it is given', [
        for (final name in named)
          if (name != looped)
            'final ${pairs[name]!.type} $name = ${pairs[name]!.first};',
        'for (final $loopedType $looped in <$loopedType>[$first, $second]) {',
        'final ${_symbol.name} built = ${_callWith(type, {for (final name in pairs.keys) name: valueOf(name)})};',
        for (final name in checked) 'expect(built.$name, ${valueOf(name)});',
        '}',
      ]),
    ];
  }

  /// The test of [getter], which returns a constant, on its class or, when
  /// it is abstract, on one of its library's extending it that leaves the
  /// getter as it is.
  List<String>? _getterTest(MethodDeclaration getter) {
    final name = getter.name.lexeme;
    final constant = ValueShapes.constantOf(getter)!;
    final matcher = switch (constant) {
      NullLiteral() => 'isNull',
      BooleanLiteral(value: true) => 'isTrue',
      BooleanLiteral(value: false) => 'isFalse',
      _ => constant.toSource(),
    };
    final target = getter.isStatic ? _symbol.name : _builtWithout(name);
    if (target == null) return null;
    return [
      _test('$name is ${constant.toSource()}', [
        'expect($target.$name, $matcher);',
      ]),
    ];
  }

  /// The test of [method], which only assigns fields: each then holds what
  /// was assigned. A value given is given twice, two different ones, and a
  /// constant is told not to be there before, as a field already holding
  /// what is expected tells nothing.
  List<String>? _assignmentTest(MethodDeclaration method) {
    final target = _built(_symbol);
    final given = _givenTo(method);
    if (target == null || given == null) return null;
    final readable = _members.readableOf(_symbol);
    final before = <String>[];
    final after = <String Function(String Function(String name) valueOf)>[];
    for (final (:field, :value) in ValueShapes.assignmentsOf(method)!) {
      final read = Identifier.isPrivateName(field)
          ? _members.getterOf(_symbol, field)
          : readable.containsKey(field)
          ? field
          : null;
      if (read == null) return null;
      switch (value) {
        case SimpleIdentifier(:final name) when given.containsKey(name):
          after.add((valueOf) => 'expect(changed.$read, ${valueOf(name)});');
        case PrefixedIdentifier(:final prefix) when !_isEnum(prefix.name):
          return null;
        case PrefixedIdentifier() ||
            BooleanLiteral() ||
            IntegerLiteral() ||
            DoubleLiteral():
          final constant = value.toSource();
          before.add('expect(changed.$read, isNot($constant));');
          after.add((_) => 'expect(changed.$read, $constant);');
        default:
          return null;
      }
    }
    final name = method.name.lexeme;
    List<String> round(String Function(String name) valueOf) {
      final arguments = given.keys.map(valueOf).join(', ');
      return [
        method.isSetter
            ? 'changed.$name = $arguments;'
            : 'changed.$name($arguments);',
        for (final check in after) check(valueOf),
      ];
    }

    String codeOf(String name, String Function(ValuePair pair) pick) =>
        given[name]!.isSame ? name : pick(given[name]!);
    return [
      _test('$name sets its values', [
        for (final MapEntry(key: name, value: pair) in given.entries)
          if (pair.isSame) 'final ${pair.type} $name = ${pair.second};',
        'final ${_symbol.name} changed = $target;',
        ...before,
        ...round((name) => codeOf(name, (pair) => pair.first)),
        if (given.values.any((pair) => !pair.isSame))
          ...round((name) => codeOf(name, (pair) => pair.second)),
      ]),
    ];
  }

  /// Two values for each parameter of [method], by name; null when one has
  /// none.
  Map<String, ValuePair>? _givenTo(MethodDeclaration method) {
    final given = <String, ValuePair>{};
    for (final parameter in method.parameters?.parameters ?? const []) {
      final name = parameter.name?.lexeme ?? '';
      final type = parameter.type?.toSource();
      final pair = parameter.isNamed || type == null
          ? null
          : _samples.pairOf(type, name: name, library: _symbol.library);
      if (pair == null) return null;
      given[name] = pair;
    }
    return given;
  }

  /// Whether [name], as the class's library sees it, is an enum of the
  /// project, whose import the test then needs.
  bool _isEnum(String name) {
    final symbol = _resolver.resolve(name, library: _symbol.library);
    return symbol != null &&
        symbol.scan.enumFirstValues.containsKey(name) &&
        _samples.pairOf(name, name: name, library: _symbol.library) != null;
  }

  /// The call building an object whose getter [name] is the class's own:
  /// one of the class, or of the first of its library's extending it that
  /// doesn't declare it again; null when none can be built.
  String? _builtWithout(String name) {
    if (_built(_symbol) case final built?) return built;
    final library = _resolver.scanOf(_symbol.library);
    for (final scan in [
      library,
      for (final part in library.parts)
        if (relativeFileOfUri(part, from: _symbol.library) case final path?)
          _resolver.scanOf(path),
    ]) {
      for (final type in scan.classes) {
        if (!type.supertypes.contains(_symbol.name)) continue;
        final symbol = _resolver.resolve(type.name, library: _symbol.library);
        if (symbol == null || _members.declares(symbol, name)) continue;
        if (_built(symbol) case final built?) return built;
      }
    }
    return null;
  }

  /// The call building one of the class [symbol] from the values it
  /// requires; null when it can't be.
  String? _built(PreviewSymbol symbol) {
    final type = symbol.scan.classNamed(symbol.name);
    if (type == null || !type.isConstructible) return null;
    final pairs = _pairsOf(type, symbol, isRequiredOnly: true);
    return pairs == null ? null : _call(type, pairs, (pair) => pair.first);
  }

  /// Two values for each parameter of the constructor of [type], declared
  /// as [symbol], by name, the optional ones left out when no value can be
  /// picked or [isRequiredOnly]; null when a required one has none.
  Map<String, ValuePair>? _pairsOf(
    PreviewClass type,
    PreviewSymbol symbol, {
    bool isRequiredOnly = false,
  }) {
    final readable = _members.readableOf(symbol);
    final pairs = <String, ValuePair>{};
    for (final parameter in type.parameters) {
      if (isRequiredOnly && !parameter.isRequired) continue;
      final inherited = readable[parameter.name];
      final written = parameter.type ?? inherited?.type;
      final pair = written == null
          ? null
          : _samples.pairOf(
              written,
              name: parameter.name,
              library: parameter.type == null
                  ? inherited!.library
                  : symbol.library,
            );
      if (pair != null) {
        pairs[parameter.name] = pair;
      } else if (parameter.isRequired) {
        return null;
      } else if (!parameter.isNamed) {
        break;
      }
    }
    return pairs;
  }

  /// The call building [type] from the values [pick] takes of [pairs].
  static String _call(
    PreviewClass type,
    Map<String, ValuePair> pairs,
    String Function(ValuePair pair) pick,
  ) => _callWith(type, {
    for (final MapEntry(key: name, value: pair) in pairs.entries)
      name: pick(pair),
  });

  /// The call building [type] from [values], code by parameter name.
  static String _callWith(PreviewClass type, Map<String, String> values) {
    final arguments = [
      for (final parameter in type.parameters)
        if (values[parameter.name] case final value?)
          parameter.isNamed ? '${parameter.name}: $value' : value,
    ];
    // Several end with a comma, as some projects want of a split call
    return arguments.length > 1
        ? '${type.constructorCall}(\n${arguments.join(',\n')},\n)'
        : '${type.constructorCall}(${arguments.join()})';
  }

  /// The test named [name] running [statements].
  String _test(String name, List<String> statements) {
    final full = _isNamed ? '${_symbol.name} $name' : name;
    final body = statements.join('\n');
    final isAsync = body.contains(_await);
    return 'test(${DartStringLiteral.quote(full)}, () '
        '${isAsync ? 'async ' : ''}{\n$body\n});';
  }
}
