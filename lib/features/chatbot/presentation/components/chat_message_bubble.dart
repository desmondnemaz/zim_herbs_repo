import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:zim_herbs_repo/features/repository/herbs/presentation/pages/herb_details.dart';
import 'package:zim_herbs_repo/features/repository/remedies/presentation/pages/remedy_details.dart';
import '../../domain/entities/chat_citation.dart';
import '../../domain/entities/chat_message.dart';

class ChatMessageBubble extends StatelessWidget {
  final ChatMessage message;

  const ChatMessageBubble({
    super.key,
    required this.message,
  });

  void _openCitation(BuildContext context, ChatCitation citation) {
    if (citation.isRemedy) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => RemedyDetailsPage(
            remedyId: citation.id,
            isPublicView: true,
          ),
        ),
      );
    } else {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => HerbDetailsPage(
            herbId: citation.id,
            isPublicView: true,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isUser = message.isUser;
    final theme = Theme.of(context);

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            mainAxisAlignment:
                isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!isUser) ...[
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: message.isError
                        ? const Color(0xFFFEE2E2)
                        : const Color(0xFFEAF5EB),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: message.isError
                          ? const Color(0xFFFCA5A5)
                          : const Color(0xFFC8E6C9),
                    ),
                  ),
                  child: Icon(
                    message.isError
                        ? Icons.error_outline_rounded
                        : Icons.auto_awesome_rounded,
                    size: 18,
                    color: message.isError
                        ? const Color(0xFFDC2626)
                        : const Color(0xFF1B5E20),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Flexible(
                child: Column(
                  crossAxisAlignment: isUser
                      ? CrossAxisAlignment.end
                      : CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: isUser
                            ? theme.colorScheme.primary
                            : (message.isError
                                ? const Color(0xFFFEF2F2)
                                : Colors.white),
                        borderRadius: BorderRadius.only(
                          topLeft: const Radius.circular(18),
                          topRight: const Radius.circular(18),
                          bottomLeft: Radius.circular(isUser ? 18 : 4),
                          bottomRight: Radius.circular(isUser ? 4 : 18),
                        ),
                        border: isUser
                            ? null
                            : Border.all(
                                color: message.isError
                                    ? const Color(0xFFFECACA)
                                    : const Color(0xFFE2E8F0),
                              ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.03),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: isUser || message.isError
                          ? SelectableText(
                              message.text,
                              style: TextStyle(
                                fontSize: 14,
                                height: 1.5,
                                color: isUser
                                    ? Colors.white
                                    : const Color(0xFF991B1B),
                              ),
                            )
                          : _FormattedMarkdownBody(text: message.text),
                    ),
                    if (!isUser && !message.isError) ...[
                      const SizedBox(height: 6),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          InkWell(
                            onTap: () async {
                              await Clipboard.setData(
                                ClipboardData(text: message.text),
                              );
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).hideCurrentSnackBar();
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Reply copied to clipboard'),
                                  duration: Duration(seconds: 2),
                                ),
                              );
                            },
                            borderRadius: BorderRadius.circular(8),
                            child: const Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 3,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.copy_rounded,
                                    size: 13.5,
                                    color: Color(0xFF64748B),
                                  ),
                                  SizedBox(width: 4),
                                  Text(
                                    'Copy',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w500,
                                      color: Color(0xFF64748B),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (!isUser && message.citations.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: message.citations.map((citation) {
                          final isRemedy = citation.isRemedy;
                          final chipColor = isRemedy
                              ? const Color(0xFF295CA2)
                              : const Color(0xFF1B5E20);
                          final chipBg = isRemedy
                              ? const Color(0xFFEBF3FC)
                              : const Color(0xFFEAF5EB);

                          return InkWell(
                            onTap: () => _openCitation(context, citation),
                            borderRadius: BorderRadius.circular(20),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: chipBg,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: chipColor.withValues(alpha: 0.25),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    isRemedy
                                        ? Icons.healing_rounded
                                        : Icons.local_florist_rounded,
                                    size: 14,
                                    color: chipColor,
                                  ),
                                  const SizedBox(width: 5),
                                  ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: 220,
                                    ),
                                    child: Text(
                                      citation.subtitle.isNotEmpty
                                          ? '${citation.title} · ${citation.subtitle}'
                                          : citation.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        color: chipColor,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Icon(
                                    Icons.open_in_new_rounded,
                                    size: 12,
                                    color: chipColor.withValues(alpha: 0.75),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Lightweight, zero-dependency Markdown renderer for assistant replies.
/// Supports headings (#, ##, ###), bullet & numbered lists, dividers (---),
/// and inline **bold**, *italic*, and `code` spans inside selectable text.
class _FormattedMarkdownBody extends StatelessWidget {
  final String text;

  const _FormattedMarkdownBody({required this.text});

  static const TextStyle _baseStyle = TextStyle(
    fontSize: 14,
    height: 1.55,
    color: Color(0xFF1E293B),
  );

  static final RegExp _headingRegex = RegExp(r'^(#{1,3})\s+(.*)$');
  static final RegExp _bulletRegex = RegExp(r'^[-*•]\s+(.*)$');
  static final RegExp _numberedRegex = RegExp(r'^(\d+\.)\s+(.*)$');
  static final RegExp _inlineRegex = RegExp(
    r'(\*\*(.+?)\*\*|\*(.+?)\*|`([^`]+)`|([^*`]+))',
  );

  List<InlineSpan> _parseInline(String line, TextStyle base) {
    final spans = <InlineSpan>[];
    for (final match in _inlineRegex.allMatches(line)) {
      if (match.group(2) != null) {
        // **bold** (may contain nested *italic* like **Fever tea (*Lippia*)**)
        spans.add(
          TextSpan(
            children: _parseInline(
              match.group(2)!,
              base.copyWith(fontWeight: FontWeight.bold),
            ),
          ),
        );
      } else if (match.group(3) != null) {
        // *italic*
        spans.add(
          TextSpan(
            text: match.group(3),
            style: base.copyWith(fontStyle: FontStyle.italic),
          ),
        );
      } else if (match.group(4) != null) {
        // `code`
        spans.add(
          TextSpan(
            text: match.group(4),
            style: base.copyWith(
              fontFamily: 'monospace',
              fontSize: (base.fontSize ?? 14) - 1,
              backgroundColor: const Color(0xFFF1F5F9),
              color: const Color(0xFF0F172A),
            ),
          ),
        );
      } else if (match.group(5) != null) {
        spans.add(TextSpan(text: match.group(5), style: base));
      } else {
        spans.add(TextSpan(text: match.group(0), style: base));
      }
    }
    return spans;
  }

  @override
  Widget build(BuildContext context) {
    final rawLines = text.replaceAll('\r\n', '\n').split('\n');
    final blocks = <Widget>[];

    for (int i = 0; i < rawLines.length; i++) {
      final line = rawLines[i].trim();

      if (line.isEmpty) {
        if (blocks.isNotEmpty) {
          blocks.add(const SizedBox(height: 6));
        }
        continue;
      }

      if (line == '---' || line == '***') {
        blocks.add(
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Divider(height: 1, color: Color(0xFFE2E8F0)),
          ),
        );
        continue;
      }

      final headingMatch = _headingRegex.firstMatch(line);
      if (headingMatch != null) {
        final level = headingMatch.group(1)!.length;
        final headingText = headingMatch.group(2)!.trim();
        final headingStyle = TextStyle(
          fontSize: level == 1 ? 16.5 : (level == 2 ? 15.5 : 14.5),
          fontWeight: FontWeight.bold,
          height: 1.4,
          color: const Color(0xFF1B5E20),
        );
        blocks.add(
          Padding(
            padding: EdgeInsets.only(top: blocks.isEmpty ? 0 : 8, bottom: 3),
            child: SelectableText.rich(
              TextSpan(children: _parseInline(headingText, headingStyle)),
            ),
          ),
        );
        continue;
      }

      final bulletMatch = _bulletRegex.firstMatch(line);
      if (bulletMatch != null) {
        final content = bulletMatch.group(1)!.trim();
        blocks.add(
          Padding(
            padding: const EdgeInsets.only(left: 4, top: 2, bottom: 2),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 7, right: 8),
                  child: Icon(
                    Icons.circle,
                    size: 6,
                    color: Color(0xFF2E7D32),
                  ),
                ),
                Expanded(
                  child: SelectableText.rich(
                    TextSpan(children: _parseInline(content, _baseStyle)),
                  ),
                ),
              ],
            ),
          ),
        );
        continue;
      }

      final numberedMatch = _numberedRegex.firstMatch(line);
      if (numberedMatch != null) {
        final numberLabel = numberedMatch.group(1)!;
        final content = numberedMatch.group(2)!.trim();
        blocks.add(
          Padding(
            padding: const EdgeInsets.only(left: 2, top: 2, bottom: 2),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Text(
                    numberLabel,
                    style: _baseStyle.copyWith(
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF1B5E20),
                    ),
                  ),
                ),
                Expanded(
                  child: SelectableText.rich(
                    TextSpan(children: _parseInline(content, _baseStyle)),
                  ),
                ),
              ],
            ),
          ),
        );
        continue;
      }

      blocks.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: SelectableText.rich(
            TextSpan(children: _parseInline(line, _baseStyle)),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: blocks,
    );
  }
}
