import '../../domain/entities/chat_message.dart';
import '../../domain/repositories/chatbot_repository.dart';
import '../datasources/chatbot_remote_datasource.dart';

class ChatbotRepositoryImpl implements ChatbotRepository {
  final ChatbotRemoteDataSource remoteDataSource;

  ChatbotRepositoryImpl(this.remoteDataSource);

  @override
  Future<ChatbotReply> askQuestion({
    required String message,
    required List<ChatMessage> history,
  }) {
    return remoteDataSource.askQuestion(message: message, history: history);
  }

  @override
  Future<RagSyncResult> syncKnowledgeBase() {
    return remoteDataSource.syncKnowledgeBase();
  }
}
