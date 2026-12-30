/// Identifiers the app uses as data, such as Firestore collection and
/// field names: named once here and never translated.
class DataKeys {
  DataKeys._();

  /// The `content` data id.
  static const String content = 'content';

  /// The extension of a file being written beside the file it replaces,
  /// moved over it once complete.
  static const String partialFile = 'partial';

  /// The `error` data id.
  static const String error = 'error';

  /// The `dart analyze` code of statements nothing reaches.
  static const String deadCode = 'dead_code';

  /// The `dart analyze` code of a label nothing jumps to.
  static const String unusedLabel = 'unused_label';

  /// The `dart analyze` code of an import nothing uses.
  static const String unusedImport = 'unused_import';

  /// The `dart analyze` code of an import another one already brings.
  static const String unnecessaryImport = 'unnecessary_import';

  /// The `word` data id: a misspelled word.
  static const String word = 'word';

  /// The `correction` data id: a misspelled word's right spelling.
  static const String correction = 'correction';

  /// The platform an agent's tool adds or removes.
  static const String platform = 'platform';

  /// The `kind` data id: which of several kinds is asked for.
  static const String kind = 'kind';

  /// The `log` data id, also git's `log` command.
  static const String log = 'log';

  /// The `name` data id.
  static const String name = 'name';

  /// The `new_name` data id: a rename's new name.
  static const String newName = 'new_name';

  /// The `new_path` data id: a move's new path.
  static const String newPath = 'new_path';

  /// The `path` data id.
  static const String path = 'path';

  /// The `text` data id.
  static const String text = 'text';

  /// The `alpha` data id.
  static const String alpha = 'alpha';

  /// The `dark` data id.
  static const String dark = 'dark';

  /// The `light` data id.
  static const String light = 'light';

  /// The HTTP `GET` method.
  static const String httpGet = 'GET';

  /// The HTTP `POST` method.
  static const String httpPost = 'POST';

  /// The `add` command of git and pub.
  static const String add = 'add';

  /// The `branch` command of git.
  static const String branch = 'branch';

  /// The `build` command of flutter.
  static const String build = 'build';

  /// The `cache` command of pub.
  static const String cache = 'cache';

  /// The `commit` command of git.
  static const String commit = 'commit';

  /// The `diff` command of git.
  static const String diff = 'diff';

  /// The `format` command of dart.
  static const String format = 'format';

  /// The `fix` command of dart.
  static const String fix = 'fix';

  /// The `gc` command of `pub cache`, pruning the pub cache.
  static const String gc = 'gc';

  /// The `get` command of pub.
  static const String get = 'get';

  /// The `gen-l10n` command of flutter, generating the localizations.
  static const String genL10n = 'gen-l10n';

  /// The CocoaPods executable.
  static const String pod = 'pod';

  /// The `git` executable.
  static const String git = 'git';

  /// The `HEAD` ref of git.
  static const String head = 'HEAD';

  /// The `index` file of git.
  static const String index = 'index';

  /// The `line` named group of a location pattern.
  static const String line = 'line';

  /// The `locali` stem a localization request names, a quick fix topic.
  static const String locali = 'locali';

  /// The `message` named group of a diagnostic pattern.
  static const String message = 'message';

  /// The `ollama` executable.
  static const String ollama = 'ollama';

  /// The `open` command of macOS.
  static const String open = 'open';

  /// The `outdated` command of pub.
  static const String outdated = 'outdated';

  /// The `pub` command of dart and flutter.
  static const String pub = 'pub';

  /// The `pull` command of git and Ollama.
  static const String pull = 'pull';

  /// The `sh` shell executable.
  static const String sh = 'sh';

  /// The `show` command of git.
  static const String show = 'show';

  /// The `value` key of a JSON object or a named group.
  static const String value = 'value';

  /// The `width` attribute or axis name.
  static const String width = 'width';

  /// The `height` attribute or axis name.
  static const String height = 'height';

  /// The `viewBox` attribute of an SVG.
  static const String viewBox = 'viewBox';

  /// The `explorer` executable of Windows.
  static const String explorer = 'explorer';

  /// The `powershell` executable of Windows.
  static const String powershell = 'powershell';

  /// The `analysis_options.yaml` key including another options file,
  /// such as a package's set of lint rules.
  static const String include = 'include';

  /// The `file` scheme of a URI.
  static const String fileScheme = 'file';

  /// The scheme of the links an AI reply's code references open, as
  /// `fide-code:2`, the third place the reply names.
  static const String codeLinkScheme = 'fide-code';

  /// The folder of `lib` a package inlined into the project goes in, one
  /// folder per package: `lib/third_party/dotted_border`.
  static const String thirdPartyFolder = 'third_party';

  /// The start of the name of a package's license file: `LICENSE`,
  /// `LICENSE.md`.
  static const String licenseFile = 'LICENSE';
}
