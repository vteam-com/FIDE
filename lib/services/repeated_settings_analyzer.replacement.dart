part of 'repeated_settings_analyzer.dart';

/// A parameter of a shared widget's constructor or of a helper: its
/// [name], the [field] it initializes (`this.text`), its [position] when positional, whether
/// a call must pass it and whether it has a default value.
typedef _Parameter = ({
  String name,
  String? field,
  int? position,
  bool isRequired,
  bool hasDefault,
});

/// What the project already has to build a repeated widget with, a shared
/// widget or a helper function: a copy of that widget is rewritten as a
/// call to it.
abstract class _Replacement {
  _Replacement(this.name, this.libraryUri, this.parameters);

  /// The name called.
  final String name;

  /// The library declaring it, imported where it is used.
  final String libraryUri;

  /// Its parameters, in order.
  final List<_Parameter> parameters;

  /// What the fix using it says, such as `Use TruncatedText`.
  String get label => AnalyzerStrings.useName(name);

  /// The parameters [declared] names, in order.
  static List<_Parameter> parametersOf(List<FormalParameterElement> declared) {
    var position = 0;
    return [
      for (final parameter in declared)
        (
          name: parameter.name ?? '',
          field: parameter is FieldFormalParameterElement
              ? parameter.field?.name
              : null,
          position: parameter.isPositional ? position++ : null,
          isRequired: parameter.isRequired,
          hasDefault: parameter.hasDefaultValue,
        ),
    ];
  }

  /// The edit rewriting [call] as a call to this, written after [keyword]:
  /// the arguments that [isFixed] says it sets itself dropped, each other
  /// one passed to its [parameterFor]. Null when an argument has no such
  /// parameter, a required parameter or a positional one before another
  /// would go unset, or an unset parameter with a default would replace
  /// the widget's own, as [isRead] says the widget is built with it.
  SourceEdit? _callReplacing(
    _WidgetCall call, {
    required bool Function(_Argument argument) isFixed,
    required _Parameter? Function(_Argument argument) parameterFor,
    required bool Function(_Parameter parameter) isRead,
    String keyword = '',
  }) {
    final positional = <int, String>{};
    final named = <String, String>{};
    final passed = <_Parameter>{};
    for (final argument in call.arguments) {
      if (isFixed(argument)) continue;
      final parameter = parameterFor(argument);
      if (parameter == null) return null;
      passed.add(parameter);
      if (parameter.position case final position?) {
        positional[position] = argument.source;
      } else {
        named[parameter.name] = argument.source;
      }
    }
    final unset = parameters.where((parameter) => !passed.contains(parameter));
    if (unset.any(
          (parameter) =>
              parameter.isRequired ||
              (parameter.hasDefault && isRead(parameter)),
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
      '$keyword$name(${arguments.join(', ')})',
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
