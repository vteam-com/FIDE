part of 'repeated_settings_analyzer.dart';

/// A public top-level function of the project returning a widget call
/// directly, such as `scaleDown(child, [alignment])` returning a
/// `FittedBox(fit: BoxFit.scaleDown, alignment: alignment, child: child)`:
/// the places building that widget alike can call it instead.
class _Helper {
  _Helper(this.name, this.libraryUri, this.parameters, this.reads);

  /// The function's name.
  final String name;

  /// The library declaring it, imported where it is used.
  final String libraryUri;

  /// Its parameters, in order.
  final List<_Parameter> parameters;

  /// The parameter each argument of the widget call reads, by argument
  /// name, such as `child` for `child: child`.
  final Map<String, String> reads;

  /// What the fix using it says: `Use scaleDown`.
  String get label => AnalyzerStrings.useName(name);

  /// The helper [function] declares, returning [node]; null when it isn't
  /// public or passes none of its parameters to [node].
  static _Helper? of(
    FunctionDeclaration function,
    InstanceCreationExpression node,
  ) {
    final name = function.name.lexeme;
    final element = function.declaredFragment?.element;
    if (name.startsWith('_') || element == null) return null;
    var position = 0;
    final parameters = <_Parameter>[
      for (final parameter in element.formalParameters)
        (
          name: parameter.name ?? '',
          field: null,
          position: parameter.isPositional ? position++ : null,
          isRequired: parameter.isRequired,
          hasDefault: parameter.hasDefaultValue,
        ),
    ];
    final reads = <String, String>{};
    var index = 0;
    for (final argument in node.argumentList.arguments) {
      final argumentName = argument is NamedArgument
          ? argument.name.lexeme
          : '${RepeatedSettingsFinding.positionalPrefix}${index++}';
      if (argument.argumentExpression
          case SimpleIdentifier(
            element: FormalParameterElement(name: final read?),
          )
          when element.formalParameters.any((p) => p.name == read)) {
        reads[argumentName] = read;
      }
    }
    // A function passing nothing on builds one widget, not any
    if (reads.isEmpty) return null;
    return _Helper(name, element.library.uri.toString(), parameters, reads);
  }

  /// The edit rewriting [call], a copy of [built] (the call this helper
  /// returns), as a call to this helper: the settings [built] fixes
  /// dropped, each other argument passed to the parameter [built] reads
  /// in its place. Null when an argument has no such parameter, a
  /// required parameter would go unset, an unset parameter with a default
  /// would replace the widget's own, or [call] must stay constant.
  SourceEdit? rewrite(_WidgetCall call, _WidgetCall built) {
    if (call.mustBeConst) return null;
    final positional = <int, String>{};
    final named = <String, String>{};
    final passed = <_Parameter>{};
    for (final argument in call.arguments) {
      if (built.settings[argument.name] == call.settings[argument.name] &&
          built.settings.containsKey(argument.name)) {
        continue;
      }
      final parameter = _parameterNamed(
        built.helper == this ? reads[argument.name] : null,
      );
      if (parameter == null) return null;
      passed.add(parameter);
      if (parameter.position case final position?) {
        positional[position] = argument.source;
      } else {
        named[parameter.name] = argument.source;
      }
    }
    final unset = {
      for (final parameter in parameters)
        if (!passed.contains(parameter)) parameter,
    };
    if (unset.any(
          (parameter) =>
              parameter.isRequired ||
              (parameter.hasDefault && reads.containsValue(parameter.name)),
        ) ||
        positional.keys.any((position) => position >= positional.length)) {
      return null;
    }
    final arguments = [
      for (var position = 0; position < positional.length; position++)
        positional[position]!,
      for (final MapEntry(:key, :value) in named.entries) '$key: $value',
    ];
    return SourceEdit(
      call.location.location.path,
      call.offset,
      call.source,
      '$name(${arguments.join(', ')})',
      importUri: call.file.scope.lookup(name).getter == null
          ? libraryUri
          : null,
    );
  }

  /// The parameter called [name]; null for none.
  _Parameter? _parameterNamed(String? name) => name == null
      ? null
      : parameters.where((parameter) => parameter.name == name).firstOrNull;
}
