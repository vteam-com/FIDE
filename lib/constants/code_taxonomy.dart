/// The names FIDE's analyses of Flutter code know: the framework's
/// widget and state classes, the app widgets, the functions opening a
/// dialog, the state management packages and the libraries plain Dart
/// types may import, and how views are named.
///
/// Plain Dart, read by the analyses written as fCheck's analyzers are
/// (the File Layout, Repeated Widget Settings and Dialogs in Views
/// reviews, coverage, previews, the project's categories), so each tells
/// these apart the same way.
abstract final class CodeTaxonomy {
  /// The app widgets, built by the files that stay at the top of `lib`.
  static const Set<String> appWidgets = {
    'CupertinoApp',
    'MaterialApp',
    'WidgetsApp',
  };

  /// The named constructor of an app widget driven by a router:
  /// `MaterialApp.router`.
  static const String routerConstructor = 'router';

  /// The functions opening a dialog.
  static const Set<String> dialogFunctions = {
    'showAdaptiveDialog',
    'showCupertinoDialog',
    'showDialog',
    'showGeneralDialog',
  };

  /// The class every widget extends.
  static const String widgetClass = 'Widget';

  /// The class a widget's `State` extends.
  static const String stateClass = 'State';

  /// The class painting on a canvas, under its own fills, not a widget's.
  static const String customPainterClass = 'CustomPainter';

  /// The method building a widget's content.
  static const String buildMethod = 'build';

  /// The class of the context a widget is built in.
  static const String buildContextClass = 'BuildContext';

  /// The name a widget's [buildMethod] gives its [buildContextClass], and
  /// the getter a `State` reads it through.
  static const String contextName = 'context';

  /// The parameter every widget takes its key in.
  static const String keyParameter = 'key';

  /// The argument a wrapper widget takes the widget below it in.
  static const String childArgument = 'child';

  /// The getter of a `State` reading the widget it belongs to.
  static const String widgetGetter = 'widget';

  /// The method of a `StatefulWidget` creating its `State`.
  static const String createState = 'createState';

  /// The method copying an object with some values replaced.
  static const String copyWith = 'copyWith';

  /// The annotation of a member overriding its superclass's.
  static const String overrideAnnotation = 'override';

  /// The function a Dart program, a test file or an app starts in.
  static const String mainFunction = 'main';

  /// The `flutter_test` function declaring a widget test, which makes a
  /// test file a widget test.
  static const String testWidgetsFunction = 'testWidgets';

  /// The functions declaring a test.
  static const Set<String> testFunctions = {'test', testWidgetsFunction};

  /// The test functions whose callback holds a test's or a group's
  /// statements: the tests, the groups and their setup and teardown hooks.
  static const Set<String> testCallbacks = {
    ...testFunctions,
    'group',
    'setUp',
    'setUpAll',
    'tearDown',
    'tearDownAll',
  };

  /// The root class of every Dart object.
  static const String objectClass = 'Object';

  /// Dart's integer type.
  static const String intType = 'int';

  /// Dart's floating-point type.
  static const String doubleType = 'double';

  /// Flutter's color class.
  static const String colorClass = 'Color';

  /// Flutter's size class: a width and a height.
  static const String sizeClass = 'Size';

  /// The set of colors of a Material theme.
  static const String colorSchemeClass = 'ColorScheme';

  /// The property of a theme holding its [colorSchemeClass]:
  /// `Theme.of(context).colorScheme`.
  static const String colorSchemeProperty = 'colorScheme';

  /// The name an unnamed constructor is torn off and referred to by:
  /// `Foo.new`.
  static const String unnamedConstructor = 'new';

  /// Dart's type of no value.
  static const String voidType = 'void';

  /// The builder of a widget from its context.
  static const String widgetBuilder = 'WidgetBuilder';

  /// The builder of a widget from its context and an index.
  static const String indexedWidgetBuilder = 'IndexedWidgetBuilder';

  /// The builder of a widget from its context and a child.
  static const String transitionBuilder = 'TransitionBuilder';

  /// An object telling its listeners when it changes.
  static const String listenable = 'Listenable';

  /// The [listenable] a class extends or mixes in to tell its listeners.
  static const String changeNotifier = 'ChangeNotifier';

  /// A [listenable] holding one value.
  static const String valueListenable = 'ValueListenable';

  /// The [changeNotifier] holding one value, a [valueListenable].
  static const String valueNotifier = 'ValueNotifier';

  /// Flutter's classes of widgets providing a value to those below them.
  static const Set<String> inheritedWidgets = {
    'InheritedModel',
    'InheritedNotifier',
    'InheritedTheme',
    'InheritedWidget',
  };

  /// The classes outside the project a widget extends: Flutter's base
  /// widget classes, and those of the packages providing their own
  /// (Riverpod, flutter_hooks, GetX, Stacked).
  static const Set<String> frameworkWidgets = {
    'AnimatedWidget',
    'ConsumerStatefulWidget',
    'ConsumerWidget',
    'GetView',
    'GetWidget',
    'HookConsumerWidget',
    'HookWidget',
    'ImplicitlyAnimatedWidget',
    ...inheritedWidgets,
    'LeafRenderObjectWidget',
    'MultiChildRenderObjectWidget',
    'ParentDataWidget',
    'PreferredSizeWidget',
    'ProxyWidget',
    'RenderObjectWidget',
    'SingleChildRenderObjectWidget',
    'SlottedMultiChildRenderObjectWidget',
    'StackedView',
    'StatefulHookConsumerWidget',
    'StatefulHookWidget',
    'StatefulWidget',
    'StatelessWidget',
    'ViewModelWidget',
    widgetClass,
  };

  /// The classes outside the project a widget's `State` extends:
  /// Flutter's, and Riverpod's `ConsumerState`.
  static const Set<String> frameworkStates = {
    'AnimatedWidgetBaseState',
    'ConsumerState',
    'ImplicitlyAnimatedWidgetState',
    stateClass,
  };

  /// The types of a builder of widgets, which a widget taking one to show
  /// declares as a field.
  static const Set<String> widgetBuilders = {
    indexedWidgetBuilder,
    'NullableIndexedWidgetBuilder',
    transitionBuilder,
    'ValueWidgetBuilder',
    widgetBuilder,
  };

  /// The framework classes the code of a widget extracted into its own
  /// file names.
  static const List<String> extractedWidgetNames = [
    buildContextClass,
    'StatelessWidget',
    widgetClass,
  ];

  /// The widgets a screen is built on.
  static const Set<String> scaffolds = {
    'CupertinoPageScaffold',
    'CupertinoTabScaffold',
    'Scaffold',
  };

  /// The classes that make a class a notifier holding state, not a model.
  static const Set<String> notifiers = {
    changeNotifier,
    listenable,
    valueListenable,
    valueNotifier,
  };

  /// The one Flutter library plain Dart types may import, for
  /// `@immutable` and collection equality.
  static const String flutterFoundation = 'package:flutter/foundation.dart';

  /// The Dart libraries plain Dart types may import.
  static const Set<String> plainDartLibraries = {
    'dart:collection',
    'dart:convert',
    'dart:core',
    'dart:math',
    'dart:typed_data',
  };

  /// The packages plain Dart types may import: annotations, value
  /// equality, immutable collections and text helpers, none doing I/O or
  /// holding state.
  static const Set<String> plainDartPackages = {
    'built_collection',
    'built_value',
    'collection',
    'dart_mappable',
    'equatable',
    'fast_immutable_collections',
    'fixnum',
    'freezed_annotation',
    'intl',
    'json_annotation',
    'meta',
    'path',
    'quiver',
    'uuid',
  };

  /// The packages reading or holding app state.
  static const Set<String> statePackages = {
    'async_redux',
    'bloc',
    'flutter_bloc',
    'flutter_mobx',
    'flutter_redux',
    'flutter_riverpod',
    'flutter_solidart',
    'get',
    'get_it',
    'hooks_riverpod',
    'hydrated_bloc',
    'mobx',
    'provider',
    'redux',
    'replay_bloc',
    'riverpod',
    'riverpod_annotation',
    'signals',
    'signals_flutter',
    'solidart',
    'stacked',
    'states_rebuilder',
    'watch_it',
  };

  /// A widget's name saying it is a screen: `HomeScreen`, `SettingsPage`.
  static final RegExp screenName = RegExp(r'(?:Screen|Page)$');

  /// A file name saying it holds a view: `home_screen`, `accounts_view`.
  static final RegExp viewFile = RegExp(r'_(?:page|screen|view)$');

  /// The words naming a view, at the end of its name (`HomeScreen`,
  /// `SettingsPage`, `AccountsView`) or `View` at its start
  /// (`ViewAccounts`).
  static final RegExp _viewWords = RegExp(
    r'(?:Page|Screen|View)$|^View(?=[A-Z])',
  );

  /// Whether the class [name] is named as a view: `HomeScreen`,
  /// `SettingsPage`, `AccountsView`, `ViewAccounts`.
  static bool isViewName(String name) => _viewWords.hasMatch(name);

  /// [name] without the words naming it a view: `Home` for `HomeScreen`,
  /// `Accounts` for `ViewAccounts`.
  static String withoutViewWords(String name) =>
      name.replaceFirst(_viewWords, '');
}
