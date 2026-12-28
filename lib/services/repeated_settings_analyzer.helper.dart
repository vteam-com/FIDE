part of 'repeated_settings_analyzer.dart';

/// A public top-level function of the project returning a widget call
/// directly, such as `scaleDown(child, [alignment])` returning a
/// `FittedBox(fit: BoxFit.scaleDown, alignment: alignment, child: child)`:
/// the places building that widget alike can call it instead.
class _Helper extends _Replacement {
  _Helper(super.name, super.libraryUri, super.parameters, this.reads);

  /// The parameter each argument of the widget call reads, by argument
  /// name, such as `child` for `child: child`.
  final Map<String, String> reads;

  /// The helper [function] declares, returning [node]; null when it isn't
  /// public or passes none of its parameters to [node].
  static _Helper? of(
    FunctionDeclaration function,
    InstanceCreationExpression node,
  ) {
    final name = function.name.lexeme;
    final element = function.declaredFragment?.element;
    if (name.startsWith('_') || element == null) return null;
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
    return _Helper(
      name,
      element.library.uri.toString(),
      _Replacement.parametersOf(element.formalParameters),
      reads,
    );
  }

  /// The edit rewriting [call], a copy of [built] (the call this helper
  /// returns), as a call to this helper: the settings [built] fixes
  /// dropped, each other argument passed to the parameter [built] reads
  /// in its place. Null when an argument has no such parameter, a
  /// required parameter would go unset, an unset parameter with a default
  /// would replace the widget's own, or [call] must stay constant.
  SourceEdit? rewrite(_WidgetCall call, _WidgetCall built) {
    if (call.mustBeConst) return null;
    return _callReplacing(
      call,
      isFixed: (argument) =>
          built.settings.containsKey(argument.name) &&
          built.settings[argument.name] == call.settings[argument.name],
      parameterFor: (argument) =>
          _parameterNamed(built.helper == this ? reads[argument.name] : null),
      isRead: (parameter) => reads.containsValue(parameter.name),
    );
  }
}
