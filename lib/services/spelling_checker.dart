import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/source_location.dart';
import 'package:fide/models/spelling_finding.dart';

/// Finds the words of Dart text that no known word matches, splitting
/// names such as `adaptiveLandscape` and `adaptive_landscape` into their
/// words first, and suggests the closest known word for each.
class SpellingChecker {
  /// Programming terms that are no English word, lowercase; Dart's
  /// keywords are known apart, and a project's own words go in its cSpell
  /// word list.
  static const Set<String> programmingTerms = {
    'addressdetails',
    'airbnb',
    'anonymized',
    'antimeridian',
    'api',
    'app',
    'appleid',
    'apps',
    'args',
    'atan',
    'auth',
    'autocomplete',
    'autofocus',
    'backend',
    'banksy',
    'bool',
    'browsable',
    'builder',
    'cache',
    'checkbox',
    'cli',
    'concat',
    'config',
    'cooldown',
    'coords',
    'cov',
    'csv',
    'ctx',
    'cupertino',
    'dart',
    'datetime',
    'dd',
    'debounce',
    'debounced',
    'denormalised',
    'dev',
    'dir',
    'dirs',
    'dispose',
    'double',
    'draggable',
    'dropdown',
    'epsg',
    'exif',
    'falsy',
    'faq',
    'fcheck',
    'filesystem',
    'firebaseapp',
    'firebasestorage',
    'firestore',
    'fixme',
    'flutter',
    'fullscreen',
    'future',
    'geocode',
    'geocoded',
    'geocoder',
    'geocodes',
    'geocoding',
    'geolocation',
    'geolocator',
    'geopoint',
    'geotagged',
    'gif',
    'glanceable',
    'google',
    'googleapis',
    'googleusercontent',
    'grayscale',
    'hardcoded',
    'hardcoding',
    'heic',
    'hitbox',
    'html',
    'http',
    'https',
    'id',
    'ids',
    'idx',
    'ifd',
    'img',
    'init',
    'initialiser',
    'initialisers',
    'instagram',
    'int',
    'ios',
    'itunes',
    'jpeg',
    'jpg',
    'json',
    'keychain',
    'latlong',
    'letterbox',
    'lib',
    'lifecycle',
    'linux',
    'lng',
    'lon',
    'luma',
    'macos',
    'main',
    'megapixel',
    'metadata',
    'microsoft',
    'mm',
    'nano',
    'netflix',
    'nominatim',
    'nullable',
    'ofx',
    'ollama',
    'openid',
    'openstreetmap',
    'overspray',
    'pano',
    'pdf',
    'plugin',
    'png',
    'popup',
    'precache',
    'precached',
    'precaching',
    'pub',
    'pubspec',
    'px',
    'qif',
    'rasterised',
    'rasterises',
    'rasterized',
    'recognisably',
    'rects',
    'regex',
    'relayouts',
    'repo',
    'resync',
    'rgb',
    'riverpod',
    'roundtrip',
    'roundtripped',
    'sankey',
    'screenshots',
    'scriptable',
    'scrollable',
    'sdk',
    'signin',
    'skia',
    'smoothstep',
    'snackbar',
    'sql',
    'sqlite',
    'src',
    'standalone',
    'state',
    'stateful',
    'stateless',
    'stream',
    'svg',
    'timeline',
    'tmp',
    'todo',
    'tooltip',
    'trackpad',
    'uber',
    'ui',
    'uid',
    'uint',
    'unawaited',
    'uncompress',
    'undecodable',
    'unrecognised',
    'unregister',
    'unregistering',
    'uploader',
    'upsample',
    'url',
    'urls',
    'username',
    'usr',
    'utf',
    'vsync',
    'vteam',
    'webp',
    'website',
    'widget',
    'widgets',
    'workflow',
    'writeln',
    'www',
    'xlsx',
    'xml',
    'yaml',
    'yyyy',
  };

  /// Splits a name into its words: runs of capitals, a capital and the
  /// lowercase letters after it, and lowercase runs, of any alphabet's
  /// letters, so `Português` reads as one word, not `portugu`.
  static final RegExp _word = RegExp(
    r'\p{Lu}+(?!\p{Ll})|\p{Lu}?\p{Ll}+',
    unicode: true,
  );

  /// A name: letters of any alphabet, digits and underscores, starting
  /// with a letter.
  static final RegExp namePattern = RegExp(
    r'\p{L}[\p{L}\p{N}_]*',
    unicode: true,
  );

  /// A key or certificate in PEM armor, from its `-----BEGIN …-----` line
  /// to the next `-----END …-----`, whose base64 reads as no words.
  static final RegExp _pemBlock = RegExp(
    r'-----BEGIN [A-Z0-9 ]+-----[\s\S]*?-----END [A-Z0-9 ]+-----',
  );

  /// The keys and certificates [text] holds in PEM armor, as ranges of
  /// offsets, which the check and Fix Word leave alone.
  static Iterable<Match> pemBlocksIn(String text) => _pemBlock.allMatches(text);

  /// [text] with its keys and certificates in PEM armor blanked, their
  /// line breaks kept, so the lines after them keep their numbers.
  static String _withoutPemBlocks(String text) => text.replaceAllMapped(
    _pemBlock,
    (block) => block[0]!.replaceAll(RegExp(r'[^\n]'), ' '),
  );

  /// A letter outside English's alphabet, such as `ê` or `ç`.
  static final RegExp _notEnglishLetter = RegExp(r'[^A-Za-z]');

  /// What no word is read from: a string's escape (`\n`, `\t`, `\x41`,
  /// `\u{1F600}`), whose letters would join the word after it, as `nblur`
  /// in `'brush\nblur'`, and a number (`0xFF2196F3`, `1e3`, `12px`).
  static final RegExp _notText = RegExp(
    r'\\(?:u\{[0-9a-fA-F]+\}|u[0-9a-fA-F]{4}|x[0-9a-fA-F]{2}|[nrtbfv])'
    r'|(?<![A-Za-z0-9_])[0-9][0-9A-Za-z_.]*',
  );

  /// The words a match of [known] is taken from, lowercase.
  final Set<String> known;

  /// The suggestion of each unknown word checked, by the word.
  final Map<String, String?> _nearest = {};

  /// Known words by their first letter, for [nearest] to scan.
  late final Map<String, List<String>> _byInitial = _indexByInitial(known);

  /// Creates a checker matching words against [known], lowercase.
  SpellingChecker(this.known);

  /// The unknown words of [text], the file at [path]: each word of each
  /// name at least [AppMetric.spellingMinWordChars] long that no known
  /// word matches, escapes and numbers left out, with its line and the
  /// closest known word; the names in [external], which the project calls
  /// into but can't rename, the 1-based lines of [skipped], and the words
  /// written with a letter outside English's alphabet (`Português`,
  /// `Français`), another language's, are not checked, nor the keys and
  /// certificates in PEM armor (`-----BEGIN PRIVATE KEY-----`).
  ///
  /// Returns the findings, how many words were checked and the distinct
  /// ones among them.
  ({List<SpellingFinding> findings, int checked, Set<String> words}) check(
    String path,
    String text, {
    Set<String> external = const {},
    Set<int> skipped = const {},
  }) {
    final findings = <SpellingFinding>[];
    final words = <String>{};
    var checked = 0;
    final lines = _withoutPemBlocks(text).split('\n');
    for (var index = 0; index < lines.length; index++) {
      if (skipped.contains(index + 1)) continue;
      final line = lines[index].replaceAll(_notText, ' ');
      for (final name in namePattern.allMatches(line)) {
        if (external.contains(name[0])) continue;
        for (final word in _word.allMatches(name.group(0)!)) {
          final written = word.group(0)!;
          final lower = written.toLowerCase();
          if (lower.length < AppMetric.spellingMinWordChars) continue;
          // Another language's word, as `Português`: the known words are
          // English
          if (_notEnglishLetter.hasMatch(written)) continue;
          checked++;
          words.add(lower);
          if (known.contains(lower) ||
              _notWords(written) ||
              _isInflection(lower)) {
            continue;
          }
          findings.add(
            SpellingFinding(
              location: SourceLocation(path, index + 1),
              word: lower,
              suggestion: nearest(lower),
            ),
          );
        }
      }
    }
    return (findings: findings, checked: checked, words: words);
  }

  /// Whether [word] is a known word with a regular ending added: `s`, `es`,
  /// `ed` or `ing`, with the base's final `e` or `y` changed where English
  /// does, as in `widgets`, `boxes`, `copied` or `studying`.
  bool _isInflection(String word) {
    for (final base in _basesOf(word)) {
      if (base.length >= AppMetric.spellingMinWordChars &&
          known.contains(base)) {
        return true;
      }
    }
    return false;
  }

  /// The base words [word] could be a regular form of: its ending removed,
  /// with an `e` or a `y` put back where English changes the base, as
  /// `copies` and `copied` from `copy`, `boxes` from `box`.
  static Iterable<String> _basesOf(String word) sync* {
    for (final ending in _endings) {
      if (!word.endsWith(ending.suffix)) continue;
      final stem = word.substring(0, word.length - ending.suffix.length);
      yield stem;
      yield '${stem}e';
      if (ending.yBase) yield '${stem}y';
    }
  }

  /// The regular endings of English words, and whether removing one may
  /// leave a base ending in `y` (`copies`, `copied`): `ies` and `ied` do.
  static const List<({String suffix, bool yBase})> _endings = [
    (suffix: 'ies', yBase: true),
    (suffix: 'ied', yBase: true),
    (suffix: 'es', yBase: false),
    (suffix: 's', yBase: false),
    (suffix: 'ed', yBase: false),
    (suffix: 'ing', yBase: false),
  ];

  /// Whether [written], unknown, is not a word to check: an acronym in
  /// capitals, or a hex colour code such as `ffd`.
  static bool _notWords(String written) =>
      written == written.toUpperCase() || _hexColor.hasMatch(written);

  /// A hex colour code's digits: letters a to f only.
  static final RegExp _hexColor = RegExp(r'^[a-fA-F]+$');

  /// The known word closest to [word], within
  /// [AppMetric.spellingMaxSuggestionDistance] edits, among the known words
  /// starting with the same letter, as a typo keeps its first letter; null
  /// when none is. Cached per word.
  String? nearest(String word) {
    if (_nearest.containsKey(word)) return _nearest[word];
    String? best;
    var bestDistance = AppMetric.spellingMaxSuggestionDistance + 1;
    for (final candidate in _byInitial[word[0]] ?? const <String>[]) {
      if ((candidate.length - word.length).abs() >= bestDistance) continue;
      final distance = _distance(word, candidate, bestDistance - 1);
      if (distance < bestDistance) {
        best = candidate;
        bestDistance = distance;
        if (distance == 1) break;
      }
    }
    return _nearest[word] = best;
  }

  /// [words] grouped by their first letter, in one pass.
  static Map<String, List<String>> _indexByInitial(Set<String> words) {
    final index = <String, List<String>>{};
    for (final word in words) {
      if (word.isEmpty) continue;
      index.putIfAbsent(word[0], () => []).add(word);
    }
    return index;
  }

  /// Rows of the edit-distance table kept at once: the current, the previous
  /// and the one before a swap of neighbours looks back to.
  static const int _rollingRows = 3;

  /// How many letters back a swap of neighbours looks, to the row and
  /// column it started from.
  static const int _swapLookBack = 2;

  /// Edits between [a] and [b], counting a swap of neighbours as one, or
  /// [limit] + 1 once they are known to be more than [limit] apart.
  static int _distance(String a, String b, int limit) {
    final rows = List.generate(
      _rollingRows,
      (_) => List<int>.filled(b.length + 1, 0),
    );
    for (var j = 0; j <= b.length; j++) {
      rows[0][j] = j;
    }
    for (var i = 1; i <= a.length; i++) {
      final current = rows[i % _rollingRows];
      final previous = rows[(i - 1) % _rollingRows];
      current[0] = i;
      var rowMinimum = current[0];
      for (var j = 1; j <= b.length; j++) {
        final cost = a[i - 1] == b[j - 1] ? 0 : 1;
        var value = [
          previous[j] + 1,
          current[j - 1] + 1,
          previous[j - 1] + cost,
        ].reduce((x, y) => x < y ? x : y);
        if (i >= _swapLookBack &&
            j >= _swapLookBack &&
            a[i - 1] == b[j - _swapLookBack] &&
            a[i - _swapLookBack] == b[j - 1]) {
          final swapped =
              rows[(i - _swapLookBack) % _rollingRows][j - _swapLookBack] + 1;
          if (swapped < value) value = swapped;
        }
        current[j] = value;
        if (value < rowMinimum) rowMinimum = value;
      }
      if (rowMinimum > limit) return limit + 1;
    }
    return rows[a.length % _rollingRows][b.length];
  }
}
