import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zim_herbs_repo/core/components/app_page_header.dart';
import 'package:zim_herbs_repo/core/utils/responsive.dart';
import 'package:zim_herbs_repo/core/utils/responsive_sizes.dart';
import '../../data/datasources/chatbot_remote_datasource.dart';
import '../../data/repositories/chatbot_repository_impl.dart';
import '../components/chat_message_bubble.dart';
import '../cubit/chatbot_cubit.dart';
import '../cubit/chatbot_state.dart';

class ChatbotPage extends StatelessWidget {
  final VoidCallback? onBack;

  const ChatbotPage({super.key, this.onBack});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) {
        final ds = ChatbotRemoteDataSource(Supabase.instance.client);
        final repo = ChatbotRepositoryImpl(ds);
        return ChatbotCubit(repo);
      },
      child: _ChatbotView(onBack: onBack),
    );
  }
}

class _ChatbotView extends StatefulWidget {
  final VoidCallback? onBack;

  const _ChatbotView({this.onBack});

  @override
  State<_ChatbotView> createState() => _ChatbotViewState();
}

class _ChatbotViewState extends State<_ChatbotView> {
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  static const List<String> _starterPrompts = [
    'What herbs help with cough and flu?',
    'How is Zumbani prepared and used?',
    'Traditional remedies for stomach pain',
    'Tell me about Moringa safety precautions',
  ];

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _submit(String text) {
    if (text.trim().isEmpty) return;
    context.read<ChatbotCubit>().sendMessage(text);
    _controller.clear();
    _scrollToBottom();
  }

  Future<void> _copyFullConversation(ChatbotState state) async {
    if (state.messages.isEmpty) return;
    final transcript = state.messages
        .where((m) => !m.isError)
        .map((m) => '${m.isUser ? "You" : "Zim Herbs AI"}:\n${m.text}')
        .join('\n\n---\n\n');

    await Clipboard.setData(ClipboardData(text: transcript));
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Full conversation copied to clipboard'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = Responsive.isDesktop(context);
    final rs = ResponsiveSize(context);
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: const Color(0xFFF3F8F2),
      appBar: isDesktop
          ? null
          : AppPageAppBar(
              title: 'AI Assistant (Testing)',
              onBack: widget.onBack,
            ),
      body: SafeArea(
        child: Column(
          children: [
            BlocBuilder<ChatbotCubit, ChatbotState>(
              builder: (context, state) {
                return AppPageHeader(
                  icon: Icons.smart_toy_rounded,
                  title: 'AI Herbal Assistant · Testing Mode',
                  subtitle:
                      'Admin-only testing environment · Hidden from public users while knowledge base is under training',
                  onBack: widget.onBack,
                  trailing: state.messages.isNotEmpty
                      ? Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              onPressed: () => _copyFullConversation(state),
                              icon: const Icon(Icons.copy_all_rounded, size: 19),
                              tooltip: 'Copy full conversation',
                              color: const Color(0xFF1B5E20),
                              style: IconButton.styleFrom(
                                backgroundColor: const Color(0xFFEAF5EB),
                                padding: const EdgeInsets.all(8),
                              ),
                            ),
                            const SizedBox(width: 8),
                            OutlinedButton.icon(
                              onPressed: () =>
                                  context.read<ChatbotCubit>().clearSession(),
                              icon: const Icon(Icons.refresh_rounded, size: 16),
                              label: const Text('New Chat'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFF1B5E20),
                                side: const BorderSide(color: Color(0xFFC8E6C9)),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                            ),
                          ],
                        )
                      : null,
                );
              },
            ),

            // ── Compact Educational Disclaimer Banner ──
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: const BoxDecoration(
                color: Color(0xFFFFFBEB),
                border: Border(
                  top: BorderSide(color: Color(0xFFFDE68A)),
                  bottom: BorderSide(color: Color(0xFFFDE68A)),
                ),
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.science_rounded,
                    size: 16,
                    color: Color(0xFFB45309),
                  ),
                  SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'TESTING MODE (Admin Only · Hidden from Public) — Knowledge base under active training. Answers are grounded strictly in currently published Zim Herbs records.',
                      style: TextStyle(
                        fontSize: 12,
                        color: Color(0xFF92400E),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // ── Chat Message Stream ──
            Expanded(
              child: BlocConsumer<ChatbotCubit, ChatbotState>(
                listener: (_, _) => _scrollToBottom(),
                builder: (context, state) {
                  if (state.messages.isEmpty) {
                    return _buildEmptyState(rs);
                  }

                  return Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 920),
                      child: ListView.builder(
                        controller: _scrollController,
                        padding: EdgeInsets.symmetric(
                          horizontal: rs.defaultPadding,
                          vertical: 16,
                        ),
                        itemCount:
                            state.messages.length + (state.isThinking ? 1 : 0),
                        itemBuilder: (context, index) {
                          if (index == state.messages.length) {
                            return _buildThinkingBubble();
                          }
                          return ChatMessageBubble(
                            message: state.messages[index],
                          );
                        },
                      ),
                    ),
                  );
                },
              ),
            ),

            // ── Composer Input Bar ──
            Container(
              padding: EdgeInsets.fromLTRB(
                rs.defaultPadding,
                10,
                rs.defaultPadding,
                14,
              ),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 920),
                  child: BlocBuilder<ChatbotCubit, ChatbotState>(
                    builder: (context, state) {
                      return Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _controller,
                              enabled: !state.isThinking,
                              textInputAction: TextInputAction.send,
                              onSubmitted: _submit,
                              minLines: 1,
                              maxLines: 4,
                              decoration: InputDecoration(
                                hintText:
                                    'Ask about an ailment, herb (e.g. Zumbani), or preparation...',
                                hintStyle: const TextStyle(
                                  fontSize: 13.5,
                                  color: Color(0xFF94A3B8),
                                ),
                                filled: true,
                                fillColor: const Color(0xFFF8FAFC),
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 12,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(24),
                                  borderSide: const BorderSide(
                                    color: Color(0xFFE2E8F0),
                                  ),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(24),
                                  borderSide: const BorderSide(
                                    color: Color(0xFFE2E8F0),
                                  ),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(24),
                                  borderSide: BorderSide(
                                    color: theme.colorScheme.primary,
                                    width: 1.5,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          FilledButton(
                            onPressed: state.isThinking
                                ? null
                                : () => _submit(_controller.text),
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFF1B5E20),
                              shape: const CircleBorder(),
                              padding: const EdgeInsets.all(14),
                            ),
                            child: const Icon(
                              Icons.send_rounded,
                              size: 20,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(ResponsiveSize rs) {
    return SingleChildScrollView(
      padding: EdgeInsets.all(rs.defaultPadding * 1.5),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF5EB),
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFFC8E6C9), width: 1.5),
                ),
                child: const Icon(
                  Icons.auto_awesome_rounded,
                  size: 36,
                  color: Color(0xFF1B5E20),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Ask the Zim Herbs Knowledge Engine',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1E293B),
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Search published Zimbabwean herbs, clinical remedies, preparation steps, and safety precautions in English, Shona, or Ndebele.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.5,
                  color: Color(0xFF64748B),
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 24),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                alignment: WrapAlignment.center,
                children: _starterPrompts.map((prompt) {
                  return ActionChip(
                    avatar: const Icon(
                      Icons.chat_bubble_outline_rounded,
                      size: 16,
                      color: Color(0xFF1B5E20),
                    ),
                    label: Text(
                      prompt,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF1E293B),
                      ),
                    ),
                    backgroundColor: Colors.white,
                    side: const BorderSide(color: Color(0xFFCBD5E1)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    onPressed: () => _submit(prompt),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildThinkingBubble() {
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: const Color(0xFFEAF5EB),
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFFC8E6C9)),
              ),
              child: const Icon(
                Icons.auto_awesome_rounded,
                size: 18,
                color: Color(0xFF1B5E20),
              ),
            ),
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Color(0xFF1B5E20),
                    ),
                  ),
                  SizedBox(width: 10),
                  Text(
                    'Searching verified herbal records...',
                    style: TextStyle(
                      fontSize: 13,
                      color: Color(0xFF64748B),
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
