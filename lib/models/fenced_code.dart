/// The fenced code blocks of a model's reply.
abstract final class FencedCode {
  /// A fenced block, optionally tagged `dart`.
  static final RegExp _block = RegExp(
    r'```\s*(?:dart)?\s*\n?(.*?)\n?```',
    caseSensitive: false,
    dotAll: true,
  );

  /// What opens and closes a block.
  static const String _fence = '```';

  /// Whether [reply] ends inside a block, cut before it was closed.
  static bool isCut(String reply) => _fence.allMatches(reply).length.isOdd;

  /// The code of each fenced block of [reply] that isn't empty, trimmed,
  /// in order.
  static List<String> blocksIn(String reply) => [
    for (final match in _block.allMatches(reply))
      if (match.group(1)?.trim() case final code? when code.isNotEmpty) code,
  ];
}
