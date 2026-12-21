import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/core_constants.dart';

/// The local Ollama models FIDE recommends, lightest first, offered in the
/// AI panel's model menu after those downloaded.
///
/// Each one calls tools, which editing files needs, and was measured with
/// `test/ai_agent_benchmark_test.dart` before joining: a model added here
/// must call tools and do as well there as [defaultModel].
enum LocalModel {
  /// Xiaomi's MiMo V2.6, a 9B model tuned for coding agents, at half the
  /// memory of Qwen3 Coder 30B and about as fast on FIDE's agent
  /// benchmark, a little less reliable on multi-file edits (9 of 11
  /// features and 10 of 11 Fix Builds passed, against all of them).
  mimo('mimo-v2.6:9b', AiStrings.miMo9b, AppMetric.aiSmallModelMinMemoryGb),

  /// Qwen3 Coder 30B, a mixture of experts running about 3B of its 30B
  /// parameters per token: the most reliable of the three on the agent
  /// benchmark's edits, and the fastest writer.
  qwenCoder(
    'qwen3-coder:30b',
    AiStrings.qwen3Coder30b,
    AppMetric.aiLargeModelMinMemoryGb,
  ),

  /// Qwen 3.8 27B, a dense model: the only one of the three answering
  /// questions about a large project right, slower to read and write.
  qwen38('qwen3.8:27b', AiStrings.qwen3827b, AppMetric.aiLargeModelMinMemoryGb);

  const LocalModel(this.tag, this.label, this.minMemoryGb);

  /// Ollama's list of the models that call tools, as FIDE's agent needs,
  /// for finding models beyond those offered.
  static const String searchUrl = 'https://ollama.com/search?c=tools';

  /// A model's Ollama tag: letters, digits and `_ . - / :`, as in
  /// `flint-1.1` or `hf.co/user/model:q4`.
  static final RegExp _tag = RegExp(r'^[\w.\-/:]+$');

  /// The command a model's page on ollama.com shows, which a pasted tag
  /// may start with: `ollama pull` or `ollama run`.
  static final RegExp _command = RegExp(r'^ollama\s+(pull|run)\s+');

  /// The lightest model, which every computer FIDE recommends a model
  /// for runs: the default when the memory is unknown or small.
  static const LocalModel defaultModel = mimo;

  /// The Ollama tag the model is downloaded and requested by.
  final String tag;

  /// The model's name in the AI panel.
  final String label;

  /// Memory of the smallest computer the model runs well on, in GB, as
  /// it takes most of it with FIDE's context window.
  final int minMemoryGb;

  /// The model FIDE answers with until another is picked, on a computer
  /// of [memoryGb]: Qwen3 Coder, the most reliable at edits, where it runs
  /// well, else the [defaultModel], as when the memory is unknown.
  static LocalModel forMemory(int? memoryGb) =>
      memoryGb != null && memoryGb >= qwenCoder.minMemoryGb
      ? qwenCoder
      : defaultModel;

  /// The offered model downloaded as [tag], or null for any other model.
  static LocalModel? ofTag(String tag) =>
      values.where((model) => model.tag == tag).firstOrNull;

  /// The Ollama tag [input] names, as typed or pasted from a model's page
  /// on ollama.com, such as `flint-1.1` or `ollama pull flint-1.1`; null
  /// when it names none.
  static String? tagFrom(String input) {
    final tag = input.trim().replaceFirst(_command, '');
    return _tag.hasMatch(tag) ? tag : null;
  }

  /// The AI panel's name of the model downloaded as [tag]: its [label]
  /// when offered, else the tag itself.
  static String labelOf(String tag) => ofTag(tag)?.label ?? tag;
}
