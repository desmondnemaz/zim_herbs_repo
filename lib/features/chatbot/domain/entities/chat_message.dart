import 'package:equatable/equatable.dart';
import 'chat_citation.dart';

enum ChatMessageRole { user, assistant }

/// A single turn in the session-only AI herbal assistant conversation.
class ChatMessage extends Equatable {
  final String id;
  final ChatMessageRole role;
  final String text;
  final DateTime timestamp;
  final List<ChatCitation> citations;
  final bool isError;

  const ChatMessage({
    required this.id,
    required this.role,
    required this.text,
    required this.timestamp,
    this.citations = const [],
    this.isError = false,
  });

  bool get isUser => role == ChatMessageRole.user;

  Map<String, String> toHistoryTurn() {
    return {
      'role': isUser ? 'user' : 'model',
      'text': text,
    };
  }

  @override
  List<Object?> get props => [id, role, text, timestamp, citations, isError];
}
