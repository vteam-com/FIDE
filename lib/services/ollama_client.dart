import 'dart:async';

import 'package:fide/constants/constants.dart';
import 'package:fide/constants/data_keys.dart';
import 'package:fide/models/local_model.dart';
import 'package:fide/models/model_message.dart';
import 'package:fide/models/text_tool_calls.dart';
import 'package:fide/services/chat_model.dart';
import 'package:fide/services/model_http.dart';
import 'package:fide/services/ollama_model_catalog.dart';
import 'package:fide/services/ollama_tool_call_repair.dart';
import 'package:http/http.dart' as http;

/// The local Ollama model as a [ChatModel]: streams prompts and chats
/// through Ollama's HTTP API to the model [OllamaClient.models] picks
/// among the downloaded ones, starting the server when it is stopped.
///
/// Failed requests throw an [AiServiceException]; requests stopped through
/// their [AiCancelToken] throw an [AiCancelledException].
class OllamaClient implements ChatModel {
  /// Path of Ollama's one-shot generation endpoint.
  static const String _generatePath = '/api/generate';

  /// Path of Ollama's chat endpoint, which supports tool calling.
  static const String _chatPath = '/api/chat';

  final ModelHttp _http;

  /// Starts the Ollama server when it is installed but stopped, returning
  /// whether it did; null when the client mustn't start it.
  final Future<bool> Function()? _startServer;

  /// Tells each server start, as [serverStarts] streams them.
  final StreamController<void> _serverStarts = StreamController<void>.broadcast(
    sync: true,
  );

  /// The warm-up in flight, so the panel asking again joins it.
  Future<void>? _warmingUp;

  /// The server start in flight, so requests sent meanwhile join it.
  Future<void>? _starting;

  /// The downloaded models, and the one requests go to.
  final OllamaModelCatalog models;

  /// Creates a client sending requests through [client] to the
  /// [preferred] model when it is downloaded, [LocalModel.defaultModel]
  /// by default. When Ollama can't be reached, [startServer] starts it,
  /// so every AI feature works whether the AI panel's setup ran or not.
  OllamaClient(
    http.Client client, {
    String? preferred,
    Future<bool> Function()? startServer,
  }) : this.withModels(
         OllamaModelCatalog(client, preferred: preferred),
         client,
         startServer: startServer,
       );

  /// Creates a client sending requests through [client] to the model
  /// [models] picks; see [OllamaClient.new].
  OllamaClient.withModels(this.models, http.Client client, {this._startServer})
    : _http = OllamaModelCatalog.httpOf(client);

  /// An event each time the client started the Ollama server, so whoever
  /// shows the setup checks it again.
  Stream<void> get serverStarts => _serverStarts.stream;

  @override
  String get name => models.model;

  @override
  bool get supportsTools => models.supportsTools;

  @override
  int? get contextBudget => AppMetric.aiContextBudgetTokens;

  /// Stops telling [serverStarts].
  void dispose() => unawaited(_serverStarts.close());

  /// Loads the model in memory, as a request with no prompt does, so the
  /// first question doesn't wait for it: a large model takes seconds to
  /// load. A model already loaded answers at once.
  @override
  Future<void> warmUp() =>
      _warmingUp ??= _loadModel().whenComplete(() => _warmingUp = null);

  @override
  Future<String> generate(
    String prompt,
    Duration timeout, {
    bool think = false,
    AiCancelToken? cancel,
    ReplyText? onText,
  }) async {
    final reply = await _stream(
      _generatePath,
      (_) => {'prompt': prompt},
      timeout,
      think: think,
      cancel: cancel,
      onText: onText,
    );
    return reply.text;
  }

  @override
  Future<Map<String, dynamic>> chat(
    List<Map<String, dynamic>> messages,
    List<Map<String, dynamic>> tools, {
    bool think = false,
    AiCancelToken? cancel,
    ReplyText? onText,
    int? maxTokens,
  }) async {
    Future<({String text, List<Object?> toolCalls})> send(bool think) =>
        _stream(
          _chatPath,
          // The same request writes the same broken call: a retry says
          // what went wrong
          (retry) => {
            'messages': retry == 0
                ? messages
                : [...messages, OllamaToolCallRepair.unreadableCall],
            'tools': tools,
          },
          AppDuration.aiToolStepTimeout,
          think: think,
          cancel: cancel,
          onText: onText,
          maxTokens: maxTokens,
        );
    var reply = await send(think);
    // Not thinking, gemma4 answers a tool's result with nothing at all,
    // ending the task on an empty reply; thinking, it reads on. Only an
    // uncapped step, an edit's, is asked again: a capped answer's thinking
    // would spend its cap, coming back empty after a longer wait
    if (!think &&
        maxTokens == null &&
        models.supportsThinking &&
        reply.text.trim().isEmpty &&
        reply.toolCalls.isEmpty) {
      reply = await send(true);
    }
    return OllamaToolCallRepair.withWrittenCalls({
      ...ModelMessage.of(ModelMessage.assistantRole, reply.text),
      if (reply.toolCalls.isNotEmpty)
        ModelMessage.toolCallsKey: reply.toolCalls,
    });
  }

  /// Sends a request with no prompt, which loads the model; a failure is
  /// left to the requests that follow, which report it.
  Future<void> _loadModel() async {
    try {
      await _stream(
        _generatePath,
        (_) => const {},
        AppDuration.aiGenerateTimeout,
        think: false,
        cancel: null,
        onText: null,
      );
    } on AiServiceException {
      // Reported by the next request
    }
  }

  /// Streams the [body] of each attempt (plus the model name) to Ollama's
  /// [path], resolving the model first when [models] hasn't, and
  /// returns the reply's text, which [onText] receives as it grows, and
  /// the tool calls it lists. A malformed tool call, which Ollama fails
  /// the request for, is asked for again with the body of the retry. When
  /// Ollama can't be reached, as when it was stopped since it last
  /// answered, it is started and the request sent again.
  ///
  /// A thinking model reasons before answering only when [think] is set:
  /// on a local model the hidden reasoning costs most of the time and
  /// energy of a request, so only tasks needing judgment ask for it. The
  /// model stays loaded for [AppDuration.aiModelKeepAlive] so the next
  /// request doesn't reload it, with one [AppMetric.aiContextTokens]
  /// context window for every request; [maxTokens], when given, ends the
  /// reply at that many tokens.
  Future<({String text, List<Object?> toolCalls})> _stream(
    String path,
    Map<String, Object> Function(int retry) body,
    Duration timeout, {
    required bool think,
    required AiCancelToken? cancel,
    required ReplyText? onText,
    int? maxTokens,
  }) async {
    if (!models.isResolved && !await models.tryResolveModel(cancel)) {
      await _startServerOnce();
    }
    Future<({String text, List<Object?> toolCalls})> send() => _send(
      path,
      body,
      timeout,
      think: think,
      cancel: cancel,
      onText: onText,
      maxTokens: maxTokens,
    );
    try {
      return await send();
    } on AiServiceException catch (e) {
      if (!e.isUnreachable || _startServer == null) rethrow;
      // Stopped since it last answered: the models may have changed too
      models.forgetResolved();
      await _startServerOnce();
      return send();
    }
  }

  /// Sends the request [_stream] describes, as it describes it.
  Future<({String text, List<Object?> toolCalls})> _send(
    String path,
    Map<String, Object> Function(int retry) body,
    Duration timeout, {
    required bool think,
    required AiCancelToken? cancel,
    required ReplyText? onText,
    int? maxTokens,
  }) => ModelHttp.retrying(cancel: cancel, (retry) async {
    final text = StringBuffer();
    final toolCalls = <Object?>[];
    await for (final chunk in _http.jsonLines(
      Uri.http(OllamaModelCatalog.ollamaHost, path),
      timeout,
      body: {
        'model': models.model,
        'stream': true,
        'keep_alive': AppDuration.aiModelKeepAlive.inSeconds,
        'options': {
          'num_ctx': AppMetric.aiContextTokens,
          'num_predict': ?maxTokens,
        },
        if (models.supportsThinking) 'think': think,
        ...body(retry),
      },
      cancel: cancel,
    )) {
      final message = chunk['message'];
      final words = message is Map
          ? message[DataKeys.content]
          : chunk['response'];
      if (words is String && words.isNotEmpty) {
        text.write(words);
        onText?.call(TextToolCalls.textBefore(text.toString()));
      }
      final calls = message is Map ? message[ModelMessage.toolCallsKey] : null;
      if (calls is List) toolCalls.addAll(calls);
    }
    return (text: text.toString(), toolCalls: toolCalls);
  });

  /// Runs [_startStoppedServer], joining the start in flight.
  Future<void> _startServerOnce() =>
      _starting ??= _startStoppedServer().whenComplete(() => _starting = null);

  /// Starts the Ollama server through [_startServer] when it is installed
  /// but stopped, telling [serverStarts], then resolves the model; not
  /// cancelled with one request, as the others sent meanwhile wait on it.
  Future<void> _startStoppedServer() async {
    final start = _startServer;
    if (start == null) return;
    try {
      if (await start()) _serverStarts.add(null);
    } on Exception {
      // Left to the request that follows, which reports Ollama unreachable
      return;
    }
    // Resolved again even when not started here: Ollama may have come up
    // meanwhile, and a request to the model picked but not downloaded
    // fails where another downloaded one would answer
    await models.tryResolveModel(null);
  }
}
