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
    'InheritedModel',
    'InheritedNotifier',
    'InheritedTheme',
    'InheritedWidget',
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
    'IndexedWidgetBuilder',
    'NullableIndexedWidgetBuilder',
    'TransitionBuilder',
    'ValueWidgetBuilder',
    'WidgetBuilder',
  };

  /// The framework classes the code of a widget extracted into its own
  /// file names.
  static const List<String> extractedWidgetNames = [
    'BuildContext',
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
    'ChangeNotifier',
    'Listenable',
    'ValueListenable',
    'ValueNotifier',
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
