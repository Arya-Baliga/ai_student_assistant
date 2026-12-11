import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../models/chat_message.dart';
import '../theme/theme_controller.dart';
import '../utils/time_format.dart';

class MessageBubble extends StatelessWidget {
  const MessageBubble({
    super.key,
    required this.message,
    this.highlight = '',
    this.isFavorite = false,
    this.onCopy,
    this.onToggleFavorite,
    this.onEdit,
  });

  final ChatMessage message;
  final String highlight;
  final bool isFavorite;
  final VoidCallback? onCopy;
  final VoidCallback? onToggleFavorite;
  final VoidCallback? onEdit;

  List<InlineSpan> _spans(String text, ColorScheme colors) {
    if (highlight.isEmpty) return [TextSpan(text: text)];
    final pattern = RegExp(RegExp.escape(highlight), caseSensitive: false);
    final spans = <InlineSpan>[];
    var start = 0;
    for (final match in pattern.allMatches(text)) {
      if (match.start > start) {
        spans.add(TextSpan(text: text.substring(start, match.start)));
      }
      spans.add(TextSpan(
        text: match.group(0),
        style: TextStyle(
          backgroundColor: colors.tertiaryContainer,
          color: colors.onTertiaryContainer,
          fontWeight: FontWeight.w600,
        ),
      ));
      start = match.end;
    }
    if (start < text.length) spans.add(TextSpan(text: text.substring(start)));
    return spans;
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isUser = message.isUser;
    final background = message.hasFailed
        ? colors.errorContainer
        : isUser
        ? colors.primaryContainer
        : colors.surfaceContainerHighest;
    final foreground = message.hasFailed
        ? colors.onErrorContainer
        : isUser
        ? colors.onPrimaryContainer
        : colors.onSurface;

    return ValueListenableBuilder<double>(
      valueListenable: messageFontSize,
      builder: (context, fontSize, _) {
        final metaSize = math.max(11.0, fontSize * 0.75);
        final metaStyle = TextStyle(
          fontSize: metaSize,
          color: foreground.withValues(alpha: 0.75),
        );
        final done = !message.isStreaming && !message.hasFailed;

        return Align(
          alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final maxWidth = math.min(620.0, constraints.maxWidth * 0.88);
              return ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxWidth),
                child: Container(
                  margin: const EdgeInsets.symmetric(vertical: 5),
                  padding: const EdgeInsets.fromLTRB(14, 11, 14, 6),
                  decoration: BoxDecoration(
                    color: background,
                    borderRadius: BorderRadius.only(
                      topLeft: const Radius.circular(18),
                      topRight: const Radius.circular(18),
                      bottomLeft: Radius.circular(isUser ? 18 : 4),
                      bottomRight: Radius.circular(isUser ? 4 : 18),
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text.rich(
                        TextSpan(children: _spans(message.text, colors)),
                        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          fontSize: fontSize,
                          height: 1.4,
                          color: foreground,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (message.isStreaming) ...[
                            const SizedBox(
                              width: 12,
                              height: 12,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                            Text('Streaming…', style: metaStyle),
                          ] else if (message.hasFailed)
                            Text('Incomplete response', style: metaStyle)
                          else
                            Text(formatMessageTime(message.createdAt),
                                style: metaStyle),
                          if (done && onEdit != null)
                            _action(Icons.edit_outlined, 'Edit question',
                                onEdit!, foreground),
                          if (done && onCopy != null)
                            _action(Icons.copy_rounded, 'Copy response',
                                onCopy!, foreground),
                          if (done && onToggleFavorite != null)
                            _action(
                              isFavorite
                                  ? Icons.star_rounded
                                  : Icons.star_border_rounded,
                              isFavorite
                                  ? 'Remove from favorites'
                                  : 'Save to favorites',
                              onToggleFavorite!,
                              isFavorite ? colors.tertiary : foreground,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _action(
      IconData icon, String tooltip, VoidCallback onPressed, Color color) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Icon(icon, size: 18, color: color),
      padding: const EdgeInsets.all(6),
      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
      visualDensity: VisualDensity.compact,
    );
  }
}