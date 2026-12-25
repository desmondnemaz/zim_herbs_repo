import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:uuid/uuid.dart';
import '../../domain/entities/chat_message.dart';
import '../../domain/repositories/chatbot_repository.dart';
import 'chatbot_state.dart';

/// Manages the session-only AI Herbal Assistant conversation.
class ChatbotCubit extends Cubit<ChatbotState> {
  final ChatbotRepository _repository;
  final Uuid _uuid = const Uuid();

  ChatbotCubit(this._repository) : super(const ChatbotState());

  Future<void> sendMessage(String rawText) async {
    final text = rawText.trim();
    if (text.isEmpty || state.isThinking) return;

    final priorHistory = List<ChatMessage>.from(state.messages);

    final userMessage = ChatMessage(
      id: _uuid.v4(),
      role: ChatMessageRole.user,
      text: text,
      timestamp: DateTime.now(),
    );

    emit(
      state.copyWith(
        messages: [...state.messages, userMessage],
        isThinking: true,
      ),
    );

    try {
      final reply = await _repository.askQuestion(
        message: text,
        history: priorHistory,
      );

      final assistantMessage = ChatMessage(
        id: _uuid.v4(),
        role: ChatMessageRole.assistant,
        text: reply.answer,
        timestamp: DateTime.now(),
        citations: reply.citations,
      );

      emit(
        state.copyWith(
          messages: [...state.messages, assistantMessage],
          isThinking: false,
        ),
      );
    } catch (e) {
      final errorText = _friendlyError(e.toString());
      final errorMessage = ChatMessage(
        id: _uuid.v4(),
        role: ChatMessageRole.assistant,
        text: errorText,
        timestamp: DateTime.now(),
        isError: true,
      );

      emit(
        state.copyWith(
          messages: [...state.messages, errorMessage],
          isThinking: false,
        ),
      );
    }
  }

  void clearSession() {
    emit(const ChatbotState());
  }

  String _friendlyError(String raw) {
    final lower = raw.toLowerCase();
    if (lower.contains('functionnotfound') ||
        lower.contains('http 404') ||
        lower.contains('requested function was not found')) {
      return 'The AI assistant Edge Function (`herb-rag-chat`) was not found on Supabase. Please deploy it with the exact name `herb-rag-chat` (see docs/rag_chatbot_setup.md).\n\nDetails: $raw';
    }
    if (lower.contains('socketexception') || lower.contains('failed host lookup')) {
      return 'Could not reach the AI assistant. Please check your internet connection and try again.';
    }
    return 'I ran into an issue retrieving herbal records. Please try again in a moment.\n\nDetails: $raw';
  }
}
