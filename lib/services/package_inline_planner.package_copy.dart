part of 'package_inline_planner.dart';

/// The files of a package copied into the project, each parsed once: the
/// declarations kept in each, the names they declare and refer to, and
/// the files of the copy each directive names.
class _PackageCopy {
  /// Creates the copy of [copied], of the package's [files], keeping the
  /// declarations starting on the lines [kept] lists by file, the copy's
  /// `package:` URIs starting with [copyUri].
  _PackageCopy(this.files, this.kept, this.copied, this.copyUri);

  /// The package's files.
  final _PackageFiles files;

  /// The package copied.
  PackageUsage get usage => files.usage;

  /// The lines the declarations kept start on, by file.
  final Map<String, Set<int>> kept;

  /// The package's files copied, by absolute path.
  final Set<String> copied;

  /// What the `package:` URIs of the copy start with.
  final String copyUri;

  /// The file at [source] as copied: the declarations kept and the
  /// directives naming a file of the copy, its `package:` URIs naming the
  /// copy, each import of a file re-exporting others importing instead
  /// the files declaring what [source] uses, which keeps the package's
  /// own import cycles out of the project; its library name, which the
  /// copy no longer needs, dropped, as its parts name it by URI.
  String of(String source) {
    final parsed = files.parsedOf(source);
    final content = parsed.content;
    final imported = {
      for (final directive
          in parsed.unit.directives.whereType<ImportDirective>())
        ?files.targetOf(directive, source),
    };
    final edits = <TextEdit>[];
    for (final directive in parsed.unit.directives) {
      final target = directive is UriBasedDirective
          ? files.targetOf(directive, source)
          : null;
      if (directive is PartOfDirective) {
        if (files.owners[source] case final owner?) {
          edits.add(
            TextEdit.wholeLines(
              content,
              directive.offset,
              directive.end,
              "part of '${_relativeUri(owner, source)}';\n",
            ),
          );
        }
      } else if (directive is LibraryDirective ||
          (target != null && !copied.contains(target))) {
        edits.add(
          TextEdit.wholeLines(content, directive.offset, directive.end),
        );
      } else if (_rewiredImport(directive, target, source, imported)
          case final rewired?) {
        edits.add(
          TextEdit.wholeLines(
            content,
            directive.offset,
            directive.end,
            rewired,
          ),
        );
      } else if (directive case UriBasedDirective(:final uri)) {
        final inLib = libPathOfUri(uri.stringValue ?? '', usage.package);
        if (inLib != null) {
          edits.add(PackageInlinePlanner.uriEdit(uri, '$copyUri$inLib'));
        }
      }
    }
    for (final declaration in parsed.unit.declarations) {
      if (!_isKept(declaration, source)) {
        edits.add(
          TextEdit.wholeLines(content, declaration.offset, declaration.end),
        );
      }
    }
    return TextEdit.applyAll(content, edits);
  }

  /// The imports [source] writes in place of [directive] when it is an
  /// import of [target] that only re-exports what [source] uses: those of
  /// the files declaring it that [imported] lacks; null when it stays.
  String? _rewiredImport(
    Directive directive,
    String? target,
    String source,
    Set<String> imported,
  ) {
    if (directive is! ImportDirective || target == null) return null;
    final instead = _importsInstead(directive, target, source);
    if (instead == null) return null;
    return [
      for (final file in instead)
        if (!imported.contains(file))
          '${importDirective(_relativeUri(file, source))}\n',
    ].join();
  }

  /// The relative URI naming [file] from [source].
  static String _relativeUri(String file, String source) =>
      p.url.joinAll(p.split(p.relative(file, from: p.dirname(source))));

  /// The files of the copy [source] imports in place of [directive], an
  /// import of [target] that only re-exports what [source] uses, as
  /// written without a prefix or `show` and `hide`; null when [source]
  /// uses what [target] itself declares, so the import stays.
  List<String>? _importsInstead(
    ImportDirective directive,
    String target,
    String source,
  ) {
    if (directive.prefix != null ||
        directive.combinators.isNotEmpty ||
        directive.configurations.isNotEmpty) {
      return null;
    }
    // Its parts use what it imports too
    final uses = {
      for (final file in [source, ..._partsOf(source)]) ..._referencedIn(file),
    };
    final providers = [
      for (final file in files.exported(target, follow: copied.contains))
        if ([file, ..._partsOf(file)].expand(_declaredIn).any(uses.contains))
          file,
    ];
    return providers.contains(target) ? null : providers;
  }

  /// The parts of the library at [library] the copy holds.
  Iterable<String> _partsOf(String library) => [
    for (final MapEntry(key: part, value: owner) in files.owners.entries)
      if (owner == library && copied.contains(part)) part,
  ];

  /// The names the declarations kept in [path] declare, an extension's
  /// members included, as they are used without its name.
  Set<String> _declaredIn(String path) => {
    for (final declaration in _kept(path)) ...[
      ...namesOf(declaration),
      for (final member in membersOf(declaration))
        if (declaration is ExtensionDeclaration && member is MethodDeclaration)
          member.name.lexeme,
    ],
  };

  /// The names the declarations kept in [path] write.
  Set<String> _referencedIn(String path) => {
    for (final declaration in _kept(path))
      for (final token in identifierTokens(declaration)) token.lexeme,
  };

  /// The declarations kept in [path].
  Iterable<CompilationUnitMember> _kept(String path) => files
      .parsedOf(path)
      .unit
      .declarations
      .where((declaration) => _isKept(declaration, path));

  /// Whether [declaration], in [path], is kept: it starts on a line
  /// [kept] lists.
  bool _isKept(CompilationUnitMember declaration, String path) =>
      kept[path]?.contains(
        files
            .parsedOf(path)
            .lineInfo
            .lineAt(declaration.firstTokenAfterCommentAndMetadata.offset),
      ) ??
      false;
}
