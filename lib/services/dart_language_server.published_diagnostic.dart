part of 'dart_language_server.dart';

/// A diagnostic the language server published, with its name and the
/// places it points at, which CodeForge's [LspErrors] leaves out.
class PublishedDiagnostic extends LspErrors {
  /// Creates the diagnostic named [code], null when the server gave none,
  /// pointing at [contexts].
  PublishedDiagnostic({
    required super.severity,
    required super.range,
    required super.message,
    required this.code,
    required this.contexts,
  });

  /// The diagnostic's name, such as `unused_import`; null when the server
  /// gave none.
  final String? code;

  /// The places it points at, such as the first definition of a name
  /// defined twice: its related information.
  final List<PrintedContext> contexts;
}
