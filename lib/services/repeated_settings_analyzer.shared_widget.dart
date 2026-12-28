part of 'repeated_settings_analyzer.dart';

/// A project widget under `lib/widgets/` whose `build` returns the
/// widget a clone repeats, such as a `TruncatedText` returning
/// `Text(text, maxLines: 1, overflow: TextOverflow.ellipsis)`: the clone
/// can be rewritten as a call to it.
class _SharedWidget extends _Replacement {
  _SharedWidget(
    super.name,
    super.libraryUri,
    super.parameters, {
    required this.isConst,
    required this.wrappers,
  });

  /// Whether its unnamed constructor is `const`.
  final bool isConst;

  /// The widgets its `build` wraps the repeated one in, outer first, such
  /// as a `Tooltip`: what using it adds.
  final List<String> wrappers;

  /// What using it adds around the repeated widget, for the suggestion:
  /// `, which adds its Tooltip`; empty when it adds nothing.
  String get addition => wrappers.isEmpty
      ? ''
      : AnalyzerStrings.whichAddsItsWrappers(wrappers.join(', '));

  /// The shared widget [element] declares, its `build` returning the
  /// repeated widget inside [wrappers], when its unnamed constructor's
  /// parameters can be mapped; null for a generic or abstract class, or
  /// one without an unnamed constructor.
  static _SharedWidget? of(ClassElement element, List<String> wrappers) {
    final constructor = element.unnamedConstructor;
    if (constructor == null ||
        element.isAbstract ||
        element.typeParameters.isNotEmpty) {
      return null;
    }
    return _SharedWidget(
      element.name ?? '',
      element.library.uri.toString(),
      _Replacement.parametersOf(constructor.formalParameters),
      isConst: constructor.isConst,
      wrappers: wrappers,
    );
  }

  /// The edit rewriting [call], a clone of [built] (the widget this one's
  /// `build` returns), as a call to this widget: the settings [built]
  /// fixes dropped, each other argument passed to the parameter whose
  /// field [built] reads in its place. Null when an argument has no such
  /// parameter, a required parameter would go unset, a parameter with a
  /// default would replace the widget's own, [call]'s slot takes only its
  /// own kind of widget, or [call] must be constant and this widget can't.
  SourceEdit? rewrite(_WidgetCall call, _WidgetCall built) {
    if (!call.fitsWidget || (call.mustBeConst && !isConst)) return null;
    return _callReplacing(
      call,
      isFixed: (argument) => built.settings.containsKey(argument.name),
      parameterFor: (argument) => argument.name == CodeTaxonomy.keyParameter
          ? _parameterNamed(CodeTaxonomy.keyParameter)
          : _parameterOf(built.argumentNamed(argument.name)?.field),
      // An unset parameter [built] reads must leave the widget's own default
      isRead: (parameter) => built.arguments.any(
        (argument) => _parameterOf(argument.field) == parameter,
      ),
      keyword: call.isConst ? 'const ' : '',
    );
  }

  /// The parameter initializing [field]; null for none.
  _Parameter? _parameterOf(String? field) => field == null
      ? null
      : parameters.where((parameter) => parameter.field == field).firstOrNull;
}
