import 'package:fide/models/semantic_version.dart';
import 'package:pub_semver/pub_semver.dart' show Version;
import 'package:yaml/yaml.dart';
import 'package:yaml_edit/yaml_edit.dart';

/// An SDK an app's packages need a newer version of than its pubspec.yaml
/// allows: [name] (`Dart`, `Flutter`), under [key] of its `environment`,
/// at [line] (1-based), constrained by [declared] (null when unset), the
/// packages needing [needed] or later.
typedef SdkGap = ({
  String key,
  String name,
  String? declared,
  Version needed,
  int line,
});

/// The SDKs an app's packages need more of than its pubspec.yaml allows.
/// pub writes in pubspec.lock's `sdks` the SDK range every locked package
/// accepts with the app, transitive ones included: its lower bound is the
/// oldest SDK the app builds with. A pubspec allowing older SDKs claims
/// what isn't so, and runs its own code at an older language version than
/// it could. Only an app (`publish_to: none`) is checked: a package for
/// others keeps a low bound on purpose, its users' pub picking the
/// dependency versions their SDK accepts.
class SdkFloor {
  /// Creates the floor of [gaps].
  const SdkFloor(this.gaps);

  /// The floor of the app whose pubspec.yaml reads [pubspec] and whose
  /// pubspec.lock reads [lock]; no gap without a lock, for a package
  /// meant for publishing, or when either can't be read.
  factory SdkFloor.of(String pubspec, String? lock) {
    if (lock == null) return none;
    final spec = _map(pubspec);
    final sdks = _map(lock)?[_sdksKey];
    if (spec == null || sdks is! YamlMap) return none;
    if (spec[_publishToKey] != _notPublished) return none;
    final environment = spec.nodes[_environmentKey];
    final declared = environment is YamlMap ? environment : null;
    final gaps = <SdkGap>[];
    for (final (key, lockKey, name) in _sdks) {
      final floor = SemanticVersion.lowerBound(sdks[lockKey]?.toString());
      final constraint = declared?[key]?.toString();
      final allowed = SemanticVersion.lowerBound(constraint);
      if (floor == null || (allowed != null && allowed >= floor)) continue;
      gaps.add((
        key: key,
        name: name,
        declared: constraint,
        // pub often writes `>=3.13.0-0`, allowing the SDK's dev builds: an
        // app built on a stable SDK needs 3.13.0
        needed: Version(floor.major, floor.minor, floor.patch),
        line: _lineOf(declared, key) ?? _lineOf(spec, _environmentKey) ?? 1,
      ));
    }
    return SdkFloor(gaps);
  }

  /// No gap.
  static const SdkFloor none = SdkFloor([]);

  /// The pubspec key of the SDK constraints.
  static const String _environmentKey = 'environment';

  /// The pubspec.lock key of the SDK range pub resolved.
  static const String _sdksKey = 'sdks';

  /// The pubspec key telling where the package is published.
  static const String _publishToKey = 'publish_to';

  /// [_publishToKey]'s value of an app, published nowhere.
  static const String _notPublished = 'none';

  /// Each SDK: its key in the pubspec's `environment`, in pubspec.lock's
  /// `sdks`, and its name.
  static const List<(String, String, String)> _sdks = [
    ('sdk', 'dart', 'Dart'),
    ('flutter', 'flutter', 'Flutter'),
  ];

  /// The SDKs the packages need more of, in [_sdks]' order; empty when
  /// the pubspec allows none older than they need.
  final List<SdkGap> gaps;

  /// [pubspec] with each of [gaps] raised to the version the packages
  /// need, keeping its constraint's style: `^3.4.0` becomes `^3.13.0`, a
  /// range keeps its upper bound, a constraint unset or unreadable becomes
  /// `>=3.13.0`.
  static String raise(String pubspec, List<SdkGap> gaps) {
    final editor = YamlEditor(pubspec);
    if (gaps.isNotEmpty && _map(pubspec)?[_environmentKey] is! YamlMap) {
      editor.update([_environmentKey], <String, String>{});
    }
    for (final gap in gaps) {
      editor.update([_environmentKey, gap.key], raised(gap));
    }
    return editor.toString();
  }

  /// The constraint of [gap] raised to the version the packages need.
  static String raised(SdkGap gap) {
    final needed = gap.needed;
    final declared = gap.declared?.trim();
    if (declared == null) return '>=$needed';
    if (declared.startsWith('^')) return '^$needed';
    // The upper bound kept as written: pub prints `<4.0.0` back as
    // `<4.0.0-0`
    if (_lowerBound.firstMatch(declared) case final bound?) {
      return '>=$needed${declared.substring(bound.end)}';
    }
    return '>=$needed';
  }

  /// The lower bound opening a range, such as `>=3.4.0` in
  /// `>=3.4.0 <4.0.0`.
  static final RegExp _lowerBound = RegExp(r'^>=?\s*[^\s<>=]+');

  /// [yaml] as a map; null when it isn't one or isn't YAML.
  static YamlMap? _map(String yaml) {
    try {
      final map = loadYaml(yaml);
      return map is YamlMap ? map : null;
    } on YamlException {
      return null;
    }
  }

  /// The 1-based line of [key] in [map]; null when absent.
  static int? _lineOf(YamlMap? map, String key) {
    for (final node in map?.nodes.keys ?? const <Object?>[]) {
      if (node is YamlNode && node.value == key) {
        return node.span.start.line + 1;
      }
    }
    return null;
  }
}
