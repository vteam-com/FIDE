import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A quote of the code (`lib/cart.dart:12-30`) waiting to go into the AI
/// panel's prompt, put there by the editor's Ask AI; kept until the panel
/// takes it, so it lands even when the panel was hidden.
final aiPromptQuoteProvider = NotifierProvider<AiPromptQuoteNotifier, String?>(
  AiPromptQuoteNotifier.new,
);

/// Holds the quote waiting for the AI panel's prompt; null when none is.
class AiPromptQuoteNotifier extends Notifier<String?> {
  /// Starts with no quote waiting.
  @override
  String? build() => null;

  /// Has the AI panel's prompt quote [quote], a `PromptQuotes.of`.
  void quote(String quote) => state = quote;

  /// The quote waiting, leaving none; null when none is.
  String? take() {
    final quote = state;
    state = null;
    return quote;
  }
}
