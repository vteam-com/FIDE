part of 'code_edit_agent.dart';

/// What the agent may search the project for: anything for an edit, but for
/// a question only the words of it and of the names listed since, as a
/// local model otherwise searches for misspellings it guesses from memory,
/// which find nothing in the project.
class SearchScope {
  /// Files read, by path, since [restrictTo].
  final Set<String> filesRead = {};

  /// The words that may be searched for, lowercase; null for any.
  List<String>? _terms;

  /// What sets words apart.
  static final RegExp _nonWord = RegExp(r'[^a-z0-9]+');

  /// Restricts searches to the words of [question] and of the names listed
  /// from now on, and forgets the files read, until [lift]ed.
  void restrictTo(String question) {
    filesRead.clear();
    _terms = [];
    add(question);
  }

  /// Lets any text be searched for again.
  void lift() => _terms = null;

  /// Whether [text] may be searched for.
  bool allows(String text) {
    final lowered = text.toLowerCase();
    return _terms?.any((term) => term.contains(lowered)) ?? true;
  }

  /// Adds the words of [text], when restricted.
  void add(String text) {
    final lowered = text.toLowerCase();
    _terms
      ?..add(lowered)
      ..addAll(
        lowered
            .split(_nonWord)
            .where((word) => word.length >= AppMetric.aiSearchTermMinChars),
      );
  }
}
