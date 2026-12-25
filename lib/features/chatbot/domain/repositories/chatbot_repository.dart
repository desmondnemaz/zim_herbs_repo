import '../entities/chat_citation.dart';
import '../entities/chat_message.dart';

class ChatbotReply {
  final String answer;
  final List<ChatCitation> citations;

  const ChatbotReply({
    required this.answer,
    required this.citations,
  });
}

class RagSyncResult {
  final int totalPublished;
  final int synced;
  final int skipped;
  final int deleted;
  final int remaining;

  const RagSyncResult({
    required this.totalPublished,
    required this.synced,
    required this.skipped,
    required this.deleted,
    this.remaining = 0,
  });
}

/// Domain contract for the Zim Herbs RAG AI Chatbot.
abstract class ChatbotRepository {
  /// Sends a user query + recent session history to the RAG Edge Function.
  Future<ChatbotReply> askQuestion({
    required String message,
    required List<ChatMessage> history,
  });

  /// Admin-only: triggers incremental embedding sync of published records.
  Future<RagSyncResult> syncKnowledgeBase();
}
