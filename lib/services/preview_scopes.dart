import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:fide/models/dart_parse.dart';
import 'package:fide/models/preview_scan.dart';
import 'package:fide/models/unique_name.dart';
import 'package:fide/services/preview_type_resolver.dart';

part 'preview_scopes.scope_finder.dart';

/// A scope the app provides: the project's inherited widget class [type],
/// declared as [symbol], built with the type arguments [typeArguments],
/// as written in the library [library], such as
/// `InheritedControllerScope<AppProvider>` in `main.dart`.
typedef PreviewScope = ({
  PreviewSymbol symbol,
  PreviewClass type,
  List<String> typeArguments,
  String library,
});

/// Finds the scopes a project's app provides to its widgets, which a
/// preview of one of them provides as well: a widget reading a value from
/// an inherited widget of the project, such as
/// `InheritedControllerScope.of<AppProvider>(context)`, fails without it.
///
/// It reads the project's inherited widget classes and where its code
/// builds them, from the syntax alone.
class PreviewScopes {
  /// Creates the finder.
  const PreviewScopes();

  /// The scopes the project's files build, each class with its type
  /// arguments once, in file order; empty when the project declares no
  /// inherited widget.
  List<PreviewScope> of(PreviewTypeResolver resolver) {
    final declared = <String, PreviewSymbol>{};
    final files = [
      for (final path in resolver.projectFiles)
        if (!resolver.scanOf(path).isPart) path,
    ];
    for (final path in files) {
      final scan = resolver.scanOf(path);
      for (final type in scan.classes) {
        if (type.isScope && type.isConstructible) {
          declared.putIfAbsent(
            type.name,
            () => (
              name: type.name,
              path: path,
              scan: scan,
              library: path,
              import: path,
            ),
          );
        }
      }
    }
    if (declared.isEmpty) return const [];
    final word = anyWholeIdentifier(declared.keys);
    final scopes = <String, PreviewScope>{};
    for (final path in files) {
      final content = resolver.contentOf(path);
      if (!word.hasMatch(content)) continue;
      final finder = _ScopeFinder(declared.keys.toSet());
      parseDart(content).unit.accept(finder);
      for (final (name, arguments) in finder.built) {
        final symbol = declared[name]!;
        final type = symbol.scan.classNamed(name)!;
        final key = '$name<${arguments.join(', ')}>';
        if (arguments.length != type.typeParameters.length ||
            scopes.containsKey(key) ||
            resolver.resolve(name, library: path)?.path != symbol.path) {
          continue;
        }
        scopes[key] = (
          symbol: symbol,
          type: type,
          typeArguments: arguments,
          library: path,
        );
      }
    }
    return scopes.values.toList();
  }
}
