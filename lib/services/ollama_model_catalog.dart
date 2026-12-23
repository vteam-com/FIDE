import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/local_model.dart';
import 'package:fide/services/chat_model.dart';
import 'package:fide/services/model_http.dart';
import 'package:http/http.dart' as http;

/// The models the local Ollama has downloaded, and the one AI requests go
/// to: the [preferred] model when it is downloaded, else one standing in
/// for it, with what it can do (call tools, think).
class OllamaModelCatalog {
  /// Host and port Ollama listens on by default.
  static const String ollamaHost = 'localhost:11434';

  /// Path of Ollama's endpoint describing one model.
  static const String _showPath = '/api/show';

  /// Path of Ollama's endpoint listing downloaded models.
  static const String _tagsPath = '/api/tags';

  /// Key of a listed model that runs on a remote host (Ollama's cloud
  /// models), which FIDE never uses: its AI runs on this computer alone.
  static const String _remoteHostKey = 'remote_host';

  /// Capability Ollama reports for models that can call tools.
  static const String _toolsCapability = 'tools';

  /// Capability Ollama reports for models that reason before answering.
  static const String _thinkingCapability = 'thinking';

  final ModelHttp _http;

  String _preferred;

  late String _model = _preferred;

  /// The models downloaded, as the last [resolveModel] listed them.
  Set<String> _downloaded = const {};
  bool _isResolved = false;
  bool _supportsTools = true;
  bool _supportsThinking = false;

  /// Creates a catalog asking Ollama through [client], picking the
  /// [preferred] model when it is downloaded, [LocalModel.defaultModel] by
  /// default.
  OllamaModelCatalog(http.Client client, {String? preferred})
    : _preferred = preferred ?? LocalModel.defaultModel.tag,
      _http = httpOf(client);

  /// Ollama's HTTP API through [client], its failures explained.
  static ModelHttp httpOf(http.Client client) => ModelHttp(
    client,
    service: AiStrings.ollama,
    unreachableHint: AiStrings.makeSureOllamaIsInstalledAnd(ollamaHost),
    slowHint: AiStrings.aiSlowHint,
  );

  /// The address of Ollama's endpoint at [path], such as `/api/tags`.
  static Uri uriOf(String path) => Uri.http(ollamaHost, path);

  /// Whether Ollama's server answers [request]: true once it did, even
  /// with an error status, false when it can't be reached; a cancel is
  /// rethrown.
  static Future<bool> answers(Future<Object?> request) async {
    try {
      await request;
      return true;
    } on AiCancelledException {
      rethrow;
    } on AiServiceException catch (e) {
      return !e.isUnreachable;
    }
  }

  /// The model [resolveModel] picks first when it is downloaded: the
  /// one picked in the AI panel, or another one measured against it.
  String get preferred => _preferred;

  /// Makes [tag] the [preferred] model; the next request resolves the
  /// model again.
  set preferred(String tag) {
    if (tag == _preferred) return;
    _preferred = tag;
    _model = tag;
    _isResolved = false;
  }

  /// The models downloaded, by tag, as the last [resolveModel] listed
  /// them; empty until it ran.
  Set<String> get downloaded => _downloaded;

  /// Whether [model] stands in for [preferred], which isn't downloaded
  /// or can't call tools.
  bool get isFallbackModel => !_isPreferred(_model);

  /// The model requests go to; see [resolveModel].
  String get model => _model;

  /// Whether [model] can call tools; true until [resolveModel] tells.
  bool get supportsTools => _supportsTools;

  /// Whether [model] can reason before answering; false until
  /// [resolveModel] tells.
  bool get supportsThinking => _supportsThinking;

  /// Whether [resolveModel] picked [model] since the models may have
  /// changed.
  bool get isResolved => _isResolved;

  /// Forgets the model picked, as when Ollama was stopped: the models
  /// may have changed too, so the next request resolves it again.
  void forgetResolved() => _isResolved = false;

  /// Picks the model requests go to among the downloaded ones and returns
  /// it, or null when none is downloaded: [preferred] first,
  /// then any model that can call tools, then any model.
  ///
  /// Throws an [AiServiceException] when Ollama can't be reached.
  Future<String?> resolveModel({AiCancelToken? cancel}) async {
    final tags = await _http.json(
      uriOf(_tagsPath),
      AppDuration.aiSuggestionTimeout,
      cancel: cancel,
    );
    final listed = tags?['models'];
    final names = [
      if (listed is List)
        for (final entry in listed)
          if (entry is Map &&
              entry['name'] is String &&
              !entry.containsKey(_remoteHostKey))
            entry['name'] as String,
    ];
    _downloaded = names.toSet();
    if (names.isEmpty) return null;
    final candidates = [
      ...names.where(_isPreferred),
      ...names.where((name) => !_isPreferred(name)),
    ];
    var chosen = candidates.first;
    List<Object?>? capabilities;
    var canCallTools = false;
    for (final name in candidates) {
      final listed = await _capabilities(name, cancel);
      if (name == chosen) capabilities = listed;
      if (_canCallTools(listed)) {
        chosen = name;
        capabilities = listed;
        canCallTools = true;
        break;
      }
    }
    _model = chosen;
    _supportsTools = canCallTools;
    _supportsThinking = capabilities?.contains(_thinkingCapability) ?? false;
    _isResolved = true;
    return chosen;
  }

  /// Runs [resolveModel]; returns false when Ollama couldn't be reached,
  /// leaving the failure to the request that follows, which reports it.
  Future<bool> tryResolveModel(AiCancelToken? cancel) =>
      answers(resolveModel(cancel: cancel));

  /// The capabilities Ollama reports for [name], or null when it doesn't
  /// say, as older Ollama versions report none.
  Future<List<Object?>?> _capabilities(
    String name,
    AiCancelToken? cancel,
  ) async {
    final details = await _http.json(
      uriOf(_showPath),
      AppDuration.aiSuggestionTimeout,
      body: {'model': name},
      cancel: cancel,
    );
    final capabilities = details?['capabilities'];
    return capabilities is List ? capabilities : null;
  }

  /// Whether [capabilities] let a model call tools; true when unknown.
  static bool _canCallTools(List<Object?>? capabilities) =>
      capabilities == null || capabilities.contains(_toolsCapability);

  /// Whether [name] is [preferred] under any tag, or the very tag
  /// [preferred] names.
  bool _isPreferred(String name) =>
      name == preferred || name.startsWith('$preferred:');
}
