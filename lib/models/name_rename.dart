/// A rename the user asked for in so many words, such as "Rename the
/// method _addSample to _addSampleProduct in lib/home.dart", which code
/// carries out without asking the model (`PromptIntent.plainRename`).
class NameRename {
  /// Creates the rename of [name] to [newName], declared in [path] when
  /// given.
  const NameRename(this.name, this.newName, {this.path});

  /// The name to rename, or `Type.member`.
  final String name;

  /// Its new name.
  final String newName;

  /// The file declaring it, relative to the project root, as the request
  /// writes it; null when the request names none.
  final String? path;

  @override
  bool operator ==(Object other) =>
      other is NameRename &&
      other.name == name &&
      other.newName == newName &&
      other.path == path;

  @override
  int get hashCode => Object.hash(name, newName, path);

  @override
  String toString() => '$name → $newName${path == null ? '' : ' in $path'}';
}
