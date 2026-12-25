import 'package:supabase_flutter/supabase_flutter.dart';
import '../../domain/entities/chat_citation.dart';
import '../../domain/entities/chat_message.dart';
import '../../domain/repositories/chatbot_repository.dart';

/// Communicates with the Supabase Edge Functions powering the Gemini RAG pipeline.
class ChatbotRemoteDataSource {
  final SupabaseClient client;

  ChatbotRemoteDataSource(this.client);

  Future<ChatbotReply> askQuestion({
    required String message,
    required List<ChatMessage> history,
  }) async {
    final recentHistory = history
        .where((m) => !m.isError)
        .map((m) => m.toHistoryTurn())
        .toList();

    try {
      final response = await client.functions.invoke(
        'herb-rag-chat',
        body: {
          'message': message,
          'history': recentHistory,
        },
      );

      final data = response.data;
      if (data is! Map<String, dynamic>) {
        throw Exception('Unexpected response format from AI assistant.');
      }

      if (data['error'] != null) {
        throw Exception(data['error'].toString());
      }

      final answer = (data['answer'] ?? '').toString().trim();
      final rawCitations = (data['citations'] as List<dynamic>?) ?? const [];
      final citations = rawCitations
          .whereType<Map<String, dynamic>>()
          .map(ChatCitation.fromJson)
          .where((c) => c.id.isNotEmpty)
          .toList();

      return ChatbotReply(answer: answer, citations: citations);
    } on FunctionException catch (e) {
      throw Exception(_extractFunctionError(e));
    }
  }

  Future<RagSyncResult> syncKnowledgeBase() async {
    try {
      final response = await client.functions.invoke(
        'sync-rag-embeddings',
        body: const <String, dynamic>{},
      );

      final data = response.data;
      if (data is! Map<String, dynamic>) {
        throw Exception('Unexpected response format from sync service.');
      }

      if (data['error'] != null) {
        throw Exception(data['error'].toString());
      }

      return RagSyncResult(
        totalPublished: (data['total_published'] as num?)?.toInt() ?? 0,
        synced: (data['synced'] as num?)?.toInt() ?? 0,
        skipped: (data['skipped'] as num?)?.toInt() ?? 0,
        deleted: (data['deleted'] as num?)?.toInt() ?? 0,
        remaining: (data['remaining'] as num?)?.toInt() ?? 0,
      );
    } on FunctionException catch (e) {
      throw Exception(_extractFunctionError(e));
    }
  }

  String _extractFunctionError(FunctionException e) {
    final details = e.details;
    if (details is Map && details['error'] != null) {
      return 'HTTP ${e.status}: ${details['error']}';
    }
    if (details is Map && details['message'] != null) {
      return 'HTTP ${e.status}: ${details['message']}';
    }
    return 'HTTP ${e.status}: ${details ?? e.reasonPhrase ?? 'Edge Function error'}';
  }
}
