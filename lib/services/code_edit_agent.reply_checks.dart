part of 'code_edit_agent.dart';

/// Tells an answer the model gave from one that only looks like one: a
/// plan, a loop or reasoning out loud.
abstract final class ReplyChecks {
  /// A sentence saying what the AI will do next; "let me know", closing
  /// an answer, says nothing of the kind.
  static final RegExp _plan = RegExp(
    r"\b(let me(?! know)|i need to|i'll|i will|i have to)\b",
    caseSensitive: false,
  );

  /// Where a sentence ends: after its stop, before the next one.
  static final RegExp _sentenceEnd = RegExp(r'(?<=[.!?])\s+');

  /// Whether [reply] is a plan of what the AI will do rather than an answer:
  /// short, and either ending in a colon or opening or closing on what it
  /// will do next, as "Let me" or "I need to" do. A plan shown as the
  /// answer leaves the user with no result; such a phrase only in the
  /// middle of an answer makes it no plan.
  static bool isUnfinished(String reply) {
    final text = reply.trim();
    if (text.length > AppMetric.aiPlanMaxChars) return false;
    if (text.endsWith(':')) return true;
    final sentences = text.split(_sentenceEnd);
    return _plan.hasMatch(sentences.first) || _plan.hasMatch(sentences.last);
  }

  /// Whether [reply] repeats one of its lines [AppMetric.aiRepeatedLineLimit]
  /// times or more, as a local model's loop does until its reply is cut.
  static bool isLooping(String reply) {
    final counts = <String, int>{};
    for (final line in const LineSplitter().convert(reply)) {
      final text = line.trim();
      if (text.isEmpty) continue;
      final count = (counts[text] ?? 0) + 1;
      if (count >= AppMetric.aiRepeatedLineLimit) return true;
      counts[text] = count;
    }
    return false;
  }

  /// Whether [reply] reasons out loud, correcting itself as it goes ("wait,
  /// let me be precise"), so it states guesses as answers; such a reply
  /// isn't taken as the answer.
  static bool thinksAloud(String reply) => RegExp(
    r"\b(wait,|let me be|let me double|let me re-?check|let me correct)",
    caseSensitive: false,
  ).hasMatch(reply);
}
