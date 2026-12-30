import 'package:fide/models/flutter_platform.dart';
import 'package:fide/models/yaml_map.dart';
import 'package:yaml/yaml.dart';

/// Reads and edits a project's `.metadata`, where the Flutter tool keeps
/// what kind of project it is and, for `flutter migrate`, the platforms it
/// created with the revision each was created at.
///
/// Its entries are moved as whole lines, so the rest stays as it is: a
/// `YamlEditor` drops the comments after an entry it removes, and adds one
/// to the list after them.
abstract final class FlutterMetadata {
  /// Name of the file, at the project's root.
  static const String fileName = '.metadata';

  static const String _typeKey = 'project_type';
  static const String _appType = 'app';
  static const String _migrationKey = 'migration';
  static const String _platformKey = 'platform';

  /// The lists naming a platform, with how an entry of each is told to be
  /// a platform's: the platforms created, then the files `flutter migrate`
  /// leaves alone.
  static const Map<String, bool Function(YamlNode entry, FlutterPlatform of)>
  _lists = {'platforms': _isOf, 'unmanaged_files': _isUnder};

  /// Whether [yaml] says the project is no app: a plugin, a package or a
  /// module, whose platform folders are its own code, not an app's. False
  /// for a file saying nothing, as an old project's.
  static bool isNoApp(String yaml) => switch (yamlMapOf(yaml)?[_typeKey]) {
    null || _appType => false,
    _ => true,
  };

  /// [yaml] with [platform] as [created], the `.metadata` of a project just
  /// created with it, lists it, replacing what [yaml] said of it; what a
  /// list missing from [yaml] would say is left out.
  static String withPlatform(
    String yaml,
    FlutterPlatform platform, {
    required String created,
  }) {
    var edited = withoutPlatform(yaml, platform);
    for (final MapEntry(key: list, value: isPlatforms) in _lists.entries) {
      final last = _entriesOf(edited, list).lastOrNull;
      if (last == null) continue;
      final lines = edited.split('\n');
      lines.insertAll(_lastLineOf(last) + 1, [
        for (final entry in _entriesOf(created, list))
          if (isPlatforms(entry, platform)) ..._linesOf(entry, created),
      ]);
      edited = lines.join('\n');
    }
    return edited;
  }

  /// [yaml] without [platform], nor the files of its folder.
  static String withoutPlatform(String yaml, FlutterPlatform platform) {
    final lines = yaml.split('\n');
    final gone = [
      for (final MapEntry(key: list, value: isPlatforms) in _lists.entries)
        for (final entry in _entriesOf(yaml, list))
          if (isPlatforms(entry, platform)) entry,
    ];
    // From the last, so the lines removed move none still to remove
    for (final entry in gone.reversed) {
      lines.removeRange(entry.span.start.line, _lastLineOf(entry) + 1);
    }
    return lines.join('\n');
  }

  /// The entries of [list] in the `migration` section of [yaml], one or
  /// more lines each; none when it has no such list.
  static List<YamlNode> _entriesOf(String yaml, String list) {
    final migration = yamlMapOf(yaml)?[_migrationKey];
    final entries = migration is YamlMap ? migration[list] : null;
    return entries is YamlList && entries.style != CollectionStyle.FLOW
        ? entries.nodes
        : const [];
  }

  /// The lines of [entry] in [yaml].
  static List<String> _linesOf(YamlNode entry, String yaml) =>
      yaml.split('\n').sublist(entry.span.start.line, _lastLineOf(entry) + 1);

  /// The last line of [entry], that of its last value: a map's own span
  /// runs on to what follows it.
  static int _lastLineOf(YamlNode entry) =>
      (entry is YamlMap ? entry.nodes.values.last : entry).span.end.line;

  /// Whether [entry] of the platforms is [platform]'s.
  static bool _isOf(YamlNode entry, FlutterPlatform platform) =>
      entry is YamlMap && entry[_platformKey] == platform.name;

  /// Whether [entry], a file by its path from the project's root, is in
  /// [platform]'s folder.
  static bool _isUnder(YamlNode entry, FlutterPlatform platform) =>
      '${entry.value}'.startsWith('${platform.name}/');
}
