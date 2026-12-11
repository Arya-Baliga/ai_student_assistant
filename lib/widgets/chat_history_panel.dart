import 'package:material_ui/material_ui.dart';

import '../models/chat_summary.dart';
import '../utils/time_format.dart';

class ChatHistoryPanel extends StatelessWidget {
  const ChatHistoryPanel({
    super.key,
    required this.chats,
    required this.selectedId,
    required this.isLoading,
    required this.error,
    required this.onNewChat,
    required this.onSelect,
    required this.onRetry,
  });

  final List<ChatSummary> chats;
  final String selectedId;
  final bool isLoading;
  final String? error;
  final VoidCallback onNewChat;
  final ValueChanged<ChatSummary> onSelect;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: FilledButton.icon(
            onPressed: onNewChat,
            icon: const Icon(Icons.add),
            label: const Text('New chat'),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Text('Chat history', style: theme.textTheme.titleSmall),
        ),
        Expanded(child: _buildList(context)),
      ],
    );
  }

  Widget _buildList(BuildContext context) {
    if (isLoading) return const Center(child: CircularProgressIndicator());
    if (error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                error!,
                textAlign: TextAlign.center,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
              const SizedBox(height: 8),
              TextButton(onPressed: onRetry, child: const Text('Retry')),
            ],
          ),
        ),
      );
    }
    if (chats.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text('No previous chats yet.', textAlign: TextAlign.center),
        ),
      );
    }
    return ListView.builder(
      itemCount: chats.length,
      itemBuilder: (context, index) {
        final chat = chats[index];
        return ListTile(
          selected: chat.id == selectedId,
          leading: const Icon(Icons.chat_bubble_outline_rounded),
          title: Text(chat.title, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text(formatMessageTime(chat.updatedAt)),
          onTap: () => onSelect(chat),
        );
      },
    );
  }
}