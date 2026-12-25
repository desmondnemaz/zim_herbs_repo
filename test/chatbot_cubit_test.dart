import 'package:flutter_test/flutter_test.dart';
import 'package:zim_herbs_repo/features/chatbot/domain/entities/chat_citation.dart';
import 'package:zim_herbs_repo/features/chatbot/domain/entities/chat_message.dart';
import 'package:zim_herbs_repo/features/chatbot/domain/repositories/chatbot_repository.dart';
import 'package:zim_herbs_repo/features/chatbot/presentation/cubit/chatbot_cubit.dart';

class _FakeChatbotRepository implements ChatbotRepository {
  final Exception? errorToThrow;

  _FakeChatbotRepository({this.errorToThrow});

  @override
  Future<ChatbotReply> askQuestion({
    required String message,
    required List<ChatMessage> history,
  }) async {
    if (errorToThrow != null) throw errorToThrow!;
    return const ChatbotReply(
          answer: 'Boil Zumbani leaves for 10 minutes and inhale the steam.',
          citations: [
            ChatCitation(
              docType: 'remedy_case',
              id: 'rem-1',
              title: 'Zumbani Steam Inhalation',
              subtitle: 'Common Cold',
              similarity: 0.91,
            ),
          ],
        );
  }

  @override
  Future<RagSyncResult> syncKnowledgeBase() async {
    return const RagSyncResult(
      totalPublished: 10,
      synced: 10,
      skipped: 0,
      deleted: 0,
    );
  }
}

void main() {
  group('ChatbotCubit', () {
    test('appends user message and grounded assistant reply with citations',
        () async {
      final repo = _FakeChatbotRepository();
      final cubit = ChatbotCubit(repo);

      await cubit.sendMessage('How do I prepare Zumbani for flu?');

      expect(cubit.state.isThinking, isFalse);
      expect(cubit.state.messages.length, 2);
      expect(cubit.state.messages[0].isUser, isTrue);
      expect(cubit.state.messages[1].isUser, isFalse);
      expect(cubit.state.messages[1].citations.length, 1);
      expect(cubit.state.messages[1].citations.first.isRemedy, isTrue);
      expect(cubit.state.messages[1].citations.first.id, 'rem-1');

      await cubit.close();
    });

    test('handles backend failure gracefully with an error bubble', () async {
      final repo = _FakeChatbotRepository(
        errorToThrow: Exception('FunctionNotFound: 404'),
      );
      final cubit = ChatbotCubit(repo);

      await cubit.sendMessage('Any herbs for cough?');

      expect(cubit.state.isThinking, isFalse);
      expect(cubit.state.messages.length, 2);
      expect(cubit.state.messages[1].isError, isTrue);
      expect(
        cubit.state.messages[1].text,
        contains('was not found on Supabase'),
      );

      await cubit.close();
    });

    test('clearSession resets messages and thinking state', () async {
      final repo = _FakeChatbotRepository();
      final cubit = ChatbotCubit(repo);

      await cubit.sendMessage('Tell me about Moringa');
      expect(cubit.state.messages, isNotEmpty);

      cubit.clearSession();
      expect(cubit.state.messages, isEmpty);
      expect(cubit.state.isThinking, isFalse);

      await cubit.close();
    });
  });
}
