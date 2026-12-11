/// What the Git tab's commit box holds: the message typed or written by
/// the AI, and the work it started, kept while other tabs show.
class GitCommitDraft {
  /// The commit message as entered.
  final String message;

  /// Whether the AI is writing [message].
  final bool isWritingMessage;

  /// Whether a commit or an amend with the message runs.
  final bool isCommitting;

  /// Creates a draft of [message].
  const GitCommitDraft({
    this.message = '',
    this.isWritingMessage = false,
    this.isCommitting = false,
  });

  /// Whether [message] says something: Commit needs it.
  bool get hasMessage => message.trim().isNotEmpty;

  /// This draft with the fields given replaced.
  GitCommitDraft copyWith({
    String? message,
    bool? isWritingMessage,
    bool? isCommitting,
  }) => GitCommitDraft(
    message: message ?? this.message,
    isWritingMessage: isWritingMessage ?? this.isWritingMessage,
    isCommitting: isCommitting ?? this.isCommitting,
  );
}
