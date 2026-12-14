import '../../../core/models/chat_message.dart';

/// What the Statistics sheet counts, for one chat, one character or all.
///
/// The time spent is not here: it is kept per character and device in the
/// usage ledger, not in the messages.
class ChatStats {
  final int tokens;
  final int characters;
  final int messages;
  final int regenerations;
  final int deleted;

  /// When the oldest message was written; null when there is none to date.
  final int? firstMessageMs;

  const ChatStats({
    this.tokens = 0,
    this.characters = 0,
    this.messages = 0,
    this.regenerations = 0,
    this.deleted = 0,
    this.firstMessageMs,
  });

  factory ChatStats.of(Iterable<ChatSession> sessions) {
    var tokens = 0, characters = 0, messages = 0, regenerations = 0;
    var deleted = 0;
    int? first;
    for (final session in sessions) {
      // Deleted messages are gone from the session, so the counter that
      // `ChatMessageService.deleteMessages` keeps is the only trace of them.
      deleted += session.deletedMessageCount;
      for (final message in session.messages) {
        messages++;
        tokens += message.tokens ?? (message.content.length ~/ 4);
        characters += message.content.length;
        if (message.swipes.length > 1) {
          regenerations += message.swipes.length - 1;
        }
        final at = message.timestamp;
        if (at != null && (first == null || at < first)) first = at;
      }
    }
    return ChatStats(
      tokens: tokens,
      characters: characters,
      messages: messages,
      regenerations: regenerations,
      deleted: deleted,
      firstMessageMs: first,
    );
  }
}
