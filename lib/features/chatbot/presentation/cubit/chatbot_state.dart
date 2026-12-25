import 'package:equatable/equatable.dart';
import '../../domain/entities/chat_message.dart';

class ChatbotState extends Equatable {
  final List<ChatMessage> messages;
  final bool isThinking;

  const ChatbotState({
    this.messages = const [],
    this.isThinking = false,
  });

  ChatbotState copyWith({
    List<ChatMessage>? messages,
    bool? isThinking,
  }) {
    return ChatbotState(
      messages: messages ?? this.messages,
      isThinking: isThinking ?? this.isThinking,
    );
  }

  @override
  List<Object?> get props => [messages, isThinking];
}
