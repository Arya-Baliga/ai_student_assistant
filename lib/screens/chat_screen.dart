import 'dart:math' as math;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../models/chat_message.dart';
import '../models/chat_summary.dart';
import '../models/study_options.dart';
import '../services/ai_service.dart';
import '../services/chat_repository.dart';
import '../services/favorites_service.dart';
import '../theme/theme_controller.dart';
import '../utils/copy_helper.dart';
import '../utils/text_cleaner.dart';
import '../widgets/chat_history_panel.dart';
import '../widgets/edit_message_dialog.dart';
import '../widgets/message_bubble.dart';
import '../widgets/thinking_indicator.dart';
import 'favorites_screen.dart';

enum _MenuAction { fontUp, fontDown, favorites, clear, signOut }

/// Displays the current conversation, history panel and message composer.
class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key, required this.onSignOut});

  final VoidCallback onSignOut;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  final _controller = TextEditingController();
  final _inputFocus = FocusNode();
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();
  final _aiService = AiService();
  final _repository = ChatRepository();
  late final FavoritesService _favoritesService;

  List<ChatMessage> _messages = [];
  List<ChatSummary> _history = [];
  Map<String, FavoriteResponse> _favorites = {};
  late String _chatId;

  Subject _subject = Subject.general;
  StudyMode _mode = StudyMode.explain;

  bool _isLoading = false; // AI request in flight
  bool _isHistoryLoading = true;
  bool _isChatLoading = false;
  String? _historyError;
  String? _chatLoadError;
  String? _requestError;

  bool _searching = false;
  String _query = '';

  // Incremented whenever the current request must be abandoned.
  int _requestToken = 0;

  // Suggested questions shown on the empty chat screen.
  List<String> _suggestions = [];

  @override
  void initState() {
    super.initState();
    _favoritesService =
        FavoritesService(FirebaseAuth.instance.currentUser?.uid ?? 'guest');
    _chatId = _repository.newId();
    _refreshSuggestions();
    _loadHistory();
    _loadFavorites();
  }

  @override
  void dispose() {
    _requestToken++;
    _controller.dispose();
    _inputFocus.dispose();
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------- helpers

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  /// Runs a Firestore write without blocking the UI and reports failures.
  void _store(Future<void> Function() action) {
    action().catchError((Object error) {
      _showSnack(error is ChatStorageException
          ? error.message
          : 'Could not save your chat.');
    });
  }

  String _titleFrom(String text) {
    final single = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    return single.length > 120 ? '${single.substring(0, 120)}…' : single;
  }

  void _scrollToBottom({bool animate = true}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      final position = _scrollController.position;
      if (animate) {
        _scrollController.animateTo(
          position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      } else if (position.maxScrollExtent - position.pixels < 200) {
        _scrollController.jumpTo(position.maxScrollExtent);
      }
    });
  }

  void _touchHistory(String? title) {
    final now = DateTime.now();
    final index = _history.indexWhere((c) => c.id == _chatId);
    setState(() {
      if (index == -1) {
        _history.insert(
          0,
          ChatSummary(id: _chatId, title: title ?? 'New chat', updatedAt: now),
        );
      } else {
        final chat = _history.removeAt(index);
        _history.insert(0, chat.copyWith(updatedAt: now));
      }
    });
  }

  void _saveMessage(ChatMessage message, {String? title}) {
    final chatId = _chatId;
    _touchHistory(title);
    _store(() => _repository.saveMessage(chatId, message, title: title));
  }

  /// Builds the empty-screen suggestions: follow-ups based on previous chats
  /// first, then random questions for the selected subject.
  void _refreshSuggestions() {
    const templates = [
      'Go deeper on: ',
      'Give me practice questions on: ',
      'Explain with a new example: ',
    ];
    final result = <String>[];
    final seen = <String>{};
    for (final chat in _history) {
      final topic = chat.title.replaceAll('…', '').trim();
      if (topic.isEmpty || topic == 'New chat') continue;
      if (!seen.add(topic.toLowerCase())) continue;
      result.add('${templates[result.length % templates.length]}$topic');
      if (result.length == 3) break;
    }
    final pool = [..._subject.suggestions]..shuffle(math.Random());
    for (final question in pool) {
      if (result.length >= 4) break;
      result.add(question);
    }
    _suggestions = result;
  }

  // ---------------------------------------------------------------- loading

  Future<void> _loadHistory() async {
    setState(() {
      _isHistoryLoading = true;
      _historyError = null;
    });
    try {
      final chats = await _repository.loadChats();
      if (!mounted) return;
      // Keep the current chat visible if it was just created locally.
      final local = _history.where((c) => c.id == _chatId).toList();
      if (local.isNotEmpty && !chats.any((c) => c.id == _chatId)) {
        chats.insert(0, local.first);
      }
      setState(() {
        _history = chats;
        _isHistoryLoading = false;
        _refreshSuggestions();
      });
    } on ChatStorageException catch (error) {
      if (!mounted) return;
      setState(() {
        _historyError = error.message;
        _isHistoryLoading = false;
      });
    }
  }

  Future<void> _loadFavorites() async {
    try {
      final list = await _favoritesService.load();
      if (!mounted) return;
      setState(() => _favorites = {for (final f in list) f.id: f});
    } catch (_) {
      _showSnack('Could not load your favorites.');
    }
  }

  Future<void> _loadMessages(String chatId) async {
    setState(() {
      _isChatLoading = true;
      _chatLoadError = null;
    });
    try {
      final loaded = [
        for (final m in await _repository.loadMessages(chatId))
          m.isUser ? m : m.copyWith(text: cleanAnswerText(m.text)),
      ];
      if (!mounted || _chatId != chatId) return;
      setState(() {
        _messages = loaded;
        _isChatLoading = false;
        if (loaded.isNotEmpty && loaded.last.isUser) {
          _requestError = 'This question has no answer yet.';
        }
      });
      _scrollToBottom(animate: false);
    } on ChatStorageException catch (error) {
      if (!mounted || _chatId != chatId) return;
      setState(() {
        _chatLoadError = error.message;
        _isChatLoading = false;
      });
    }
  }

  // ----------------------------------------------------------- chat actions

  void _resetChat() {
    _requestToken++;
    _searchController.clear();
    setState(() {
      _messages = [];
      _chatId = _repository.newId();
      _isLoading = false;
      _isChatLoading = false;
      _chatLoadError = null;
      _requestError = null;
      _searching = false;
      _query = '';
      _refreshSuggestions();
    });
  }

  void _newChat() {
    _scaffoldKey.currentState?.closeDrawer();
    if (_messages.isEmpty && !_isChatLoading) return;
    _resetChat();
  }

  Future<void> _openChat(ChatSummary chat) async {
    _scaffoldKey.currentState?.closeDrawer();
    if (chat.id == _chatId) return;
    _requestToken++;
    _searchController.clear();
    setState(() {
      _chatId = chat.id;
      _messages = [];
      _isLoading = false;
      _requestError = null;
      _searching = false;
      _query = '';
    });
    await _loadMessages(chat.id);
  }

  Future<void> _confirmClear() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear conversation?'),
        content: const Text(
          'This removes all messages in this chat, including the saved copy.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Clear'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final chatId = _chatId;
    final wasSaved = _history.any((c) => c.id == chatId);
    _resetChat();
    setState(() {
      _history.removeWhere((c) => c.id == chatId);
      _refreshSuggestions();
    });
    if (wasSaved) _store(() => _repository.deleteChat(chatId));
  }

  Future<void> _sendMessage() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _isLoading || _isChatLoading) return;

    final isFirst = _messages.isEmpty;
    final message = ChatMessage(
      id: _repository.newId(),
      text: text,
      isUser: true,
      createdAt: DateTime.now(),
    );
    _controller.clear();
    setState(() {
      _messages = [..._messages, message];
      _requestError = null;
    });
    _saveMessage(message, title: isFirst ? _titleFrom(text) : null);
    _scrollToBottom();
    await _requestAnswer();
  }

  /// Requests an answer to the last question. Used for new questions, retries
  /// and edited questions, so no duplicate question bubble is ever added.
  Future<void> _requestAnswer() async {
    if (_isLoading) return;
    final kept = _messages.where((m) => !m.hasFailed).toList();
    if (kept.isEmpty || !kept.last.isUser) return;

    final question = kept.last;
    final prior = kept.sublist(0, kept.length - 1);
    final recent = prior.length > 6 ? prior.sublist(prior.length - 6) : prior;
    final recentContext = [
      for (final m in recent)
        {'role': m.isUser ? 'user' : 'assistant', 'content': m.text},
    ];

    final token = ++_requestToken;
    final reply = ChatMessage(
      id: _repository.newId(),
      text: '',
      isUser: false,
      createdAt: DateTime.now(),
      isStreaming: true,
    );
    setState(() {
      _messages = [...kept, reply];
      _isLoading = true;
      _requestError = null;
    });
    _scrollToBottom();

    final buffer = StringBuffer();
    try {
      await for (final chunk in _aiService.streamMessage(
        question.text,
        context: recentContext,
        subject: _subject,
        mode: _mode,
      )) {
        if (!mounted || token != _requestToken) return;
        buffer.write(chunk);
        _updateMessage(
          reply.id,
              (m) => m.copyWith(text: cleanAnswerText(buffer.toString())),
        );
        _scrollToBottom(animate: false);
      }
      if (!mounted || token != _requestToken) return;

      final finalText = cleanAnswerText(buffer.toString()).trim();
      if (finalText.isEmpty) {
        throw const AiException('The assistant returned an empty response.');
      }
      final done = reply.copyWith(text: finalText, isStreaming: false);
      _updateMessage(reply.id, (_) => done);
      _saveMessage(done);
    } on AiException catch (error) {
      _handleFailure(
        reply.id,
        cleanAnswerText(buffer.toString()),
        error.message,
        token,
      );
    } catch (_) {
      _handleFailure(
        reply.id,
        cleanAnswerText(buffer.toString()),
        'Could not reach the AI. Check your connection.',
        token,
      );
    } finally {
      if (mounted && token == _requestToken) {
        setState(() => _isLoading = false);
        _scrollToBottom();
      }
    }
  }

  void _updateMessage(String id, ChatMessage Function(ChatMessage) update) {
    setState(() {
      final index = _messages.indexWhere((m) => m.id == id);
      if (index != -1) _messages[index] = update(_messages[index]);
    });
  }

  void _handleFailure(String replyId, String partial, String message, int token) {
    if (!mounted || token != _requestToken) return;
    setState(() {
      final index = _messages.indexWhere((m) => m.id == replyId);
      if (index != -1) {
        if (partial.trim().isEmpty) {
          _messages.removeAt(index);
        } else {
          _messages[index] = _messages[index]
              .copyWith(text: partial, isStreaming: false, hasFailed: true);
        }
      }
      _requestError = message;
    });
  }

  Future<void> _editMessage(ChatMessage message) async {
    if (_isLoading) return;
    final index = _messages.indexWhere((m) => m.id == message.id);
    if (index == -1) return;

    final newText = await showEditMessageDialog(
      context,
      initialText: message.text,
      willRemoveLater: index < _messages.length - 1,
    );
    if (newText == null || !mounted || _isLoading) return;
    final trimmed = newText.trim();
    if (trimmed.isEmpty) return;

    final current = _messages.indexWhere((m) => m.id == message.id);
    if (current == -1) return;
    final removed = _messages.sublist(current + 1);
    final updated = message.copyWith(text: trimmed, createdAt: DateTime.now());
    setState(() {
      _messages = [..._messages.sublist(0, current), updated];
      _requestError = null;
    });
    if (removed.isNotEmpty) {
      final chatId = _chatId;
      _store(() => _repository.deleteMessages(
          chatId, [for (final m in removed) m.id]));
    }
    _saveMessage(updated);
    await _requestAnswer();
  }

  Future<void> _toggleFavorite(ChatMessage message) async {
    final wasFavorite = _favorites.containsKey(message.id);
    setState(() {
      if (wasFavorite) {
        _favorites.remove(message.id);
      } else {
        _favorites[message.id] = FavoriteResponse(
          id: message.id,
          text: message.text,
          savedAt: DateTime.now(),
        );
      }
    });
    try {
      await _favoritesService.saveAll(_favorites.values.toList());
      _showSnack(wasFavorite ? 'Removed from favorites' : 'Saved to favorites');
    } catch (_) {
      _showSnack('Could not update favorites.');
      _loadFavorites();
    }
  }

  Future<void> _openFavorites() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => FavoritesScreen(service: _favoritesService),
      ),
    );
    if (mounted) _loadFavorites();
  }

  void _toggleSearch() {
    setState(() {
      _searching = !_searching;
      if (!_searching) {
        _query = '';
        _searchController.clear();
      }
    });
  }

  void _onMenu(_MenuAction action) {
    switch (action) {
      case _MenuAction.fontUp:
        changeMessageFontSize(2);
      case _MenuAction.fontDown:
        changeMessageFontSize(-2);
      case _MenuAction.favorites:
        _openFavorites();
      case _MenuAction.clear:
        _confirmClear();
      case _MenuAction.signOut:
        widget.onSignOut();
    }
  }

  void _useSuggestion(String text) {
    _controller.text = text;
    _controller.selection = TextSelection.collapsed(offset: text.length);
    _inputFocus.requestFocus();
  }

  // ------------------------------------------------------------------ build

  List<ChatMessage> get _visibleMessages {
    final q = _query.toLowerCase();
    return [
      for (final m in _messages)
        if (!(m.isStreaming && m.text.isEmpty) &&
            (q.isEmpty || m.text.toLowerCase().contains(q)))
          m,
    ];
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 900;
        final panel = ChatHistoryPanel(
          chats: _history,
          selectedId: _chatId,
          isLoading: _isHistoryLoading,
          error: _historyError,
          onNewChat: _newChat,
          onSelect: _openChat,
          onRetry: _loadHistory,
        );
        return Scaffold(
          key: _scaffoldKey,
          drawer: wide ? null : Drawer(child: SafeArea(child: panel)),
          appBar: _buildAppBar(),
          body: wide
              ? Row(
            children: [
              SizedBox(width: 300, child: panel),
              const VerticalDivider(width: 1),
              Expanded(child: _buildChatArea()),
            ],
          )
              : _buildChatArea(),
        );
      },
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      centerTitle: false,
      title: const Text(
        'AI Student Assistant',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      actions: [
        IconButton(
          tooltip: _searching ? 'Close search' : 'Search conversation',
          icon: Icon(_searching ? Icons.search_off : Icons.search),
          onPressed: _toggleSearch,
        ),
        const ThemeToggleButton(),
        PopupMenuButton<_MenuAction>(
          tooltip: 'More options',
          onSelected: _onMenu,
          itemBuilder: (context) => [
            PopupMenuItem(
              enabled: false,
              child: Text('Text size: ${messageFontSize.value.round()}'),
            ),
            PopupMenuItem(
              value: _MenuAction.fontUp,
              enabled: messageFontSize.value < maxMessageFontSize,
              child: const _MenuRow(Icons.text_increase, 'Increase text size'),
            ),
            PopupMenuItem(
              value: _MenuAction.fontDown,
              enabled: messageFontSize.value > minMessageFontSize,
              child: const _MenuRow(Icons.text_decrease, 'Decrease text size'),
            ),
            const PopupMenuItem(
              value: _MenuAction.favorites,
              child: _MenuRow(Icons.star_border_rounded, 'Favorites'),
            ),
            PopupMenuItem(
              value: _MenuAction.clear,
              enabled: _messages.isNotEmpty,
              child: const _MenuRow(
                  Icons.delete_outline_rounded, 'Clear conversation'),
            ),
            const PopupMenuItem(
              value: _MenuAction.signOut,
              child: _MenuRow(Icons.logout, 'Sign out'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildChatArea() {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 900),
        child: Column(
          children: [
            if (_searching) _buildSearchBar(),
            Expanded(child: _buildBody()),
            _buildOptionsBar(),
            _buildComposer(),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _searchController,
            autofocus: true,
            decoration: InputDecoration(
              hintText: 'Search this conversation...',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _query.isEmpty
                  ? null
                  : IconButton(
                tooltip: 'Clear search',
                icon: const Icon(Icons.close),
                onPressed: () {
                  _searchController.clear();
                  setState(() => _query = '');
                },
              ),
            ),
            onChanged: (value) => setState(() => _query = value.trim()),
          ),
          if (_query.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 4, top: 6),
              child: Text('${_visibleMessages.length} matching message(s)'),
            ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_isChatLoading) return const Center(child: CircularProgressIndicator());
    if (_chatLoadError != null) return _loadErrorView();
    if (_messages.isEmpty) return _emptyState();

    final visible = _visibleMessages;
    if (_query.isNotEmpty && visible.isEmpty) return _noMatches();

    final thinking = _isLoading &&
        _messages.last.isStreaming &&
        _messages.last.text.isEmpty;
    final showError = _requestError != null && !_isLoading;
    final extra = (thinking ? 1 : 0) + (showError ? 1 : 0);

    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      itemCount: visible.length + extra,
      itemBuilder: (context, index) {
        if (index < visible.length) {
          final message = visible[index];
          return MessageBubble(
            key: ValueKey(message.id),
            message: message,
            highlight: _query,
            isFavorite: _favorites.containsKey(message.id),
            onCopy: message.isUser
                ? null
                : () => copyText(context, message.text),
            onToggleFavorite:
            message.isUser ? null : () => _toggleFavorite(message),
            onEdit: message.isUser && !_isLoading
                ? () => _editMessage(message)
                : null,
          );
        }
        return thinking ? const ThinkingIndicator() : _errorBanner();
      },
    );
  }

  Widget _errorBanner() {
    final colors = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.errorContainer,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.error_outline, color: colors.onErrorContainer),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _requestError!,
                  style: TextStyle(color: colors.onErrorContainer),
                ),
              ),
            ],
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: _isLoading ? null : _requestAnswer,
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _loadErrorView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _chatLoadError!,
              textAlign: TextAlign.center,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => _loadMessages(_chatId),
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _noMatches() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('No messages match "$_query".', textAlign: TextAlign.center),
            TextButton(
              onPressed: () {
                _searchController.clear();
                setState(() => _query = '');
              },
              child: const Text('Clear search'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _emptyState() {
    final colors = Theme.of(context).colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Icon(Icons.chat_bubble_outline_rounded,
                  size: 56, color: colors.primary),
              const SizedBox(height: 12),
              Text(
                'How can I help you learn today?',
                style: Theme.of(context).textTheme.titleLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'Subject: ${_subject.label} · Mode: ${_mode.label}',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              Text('Try asking:', style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 4),
              for (final question in _suggestions)
                Card(
                  elevation: 0,
                  margin: const EdgeInsets.symmetric(vertical: 4),
                  child: ListTile(
                    dense: true,
                    leading: const Icon(Icons.lightbulb_outline),
                    title: Text(question),
                    onTap: () => _useSuggestion(question),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _optionLabel(String text) => Center(
    child: Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Text(text, style: Theme.of(context).textTheme.labelLarge),
    ),
  );

  Widget _chip(String label, bool selected, VoidCallback onTap) => Center(
    child: Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => onTap(),
      ),
    ),
  );

  Widget _buildOptionsBar() {
    return SizedBox(
      height: 48,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        children: [
          _optionLabel('Subject'),
          for (final s in Subject.values)
            _chip(s.label, _subject == s, () {
              setState(() {
                _subject = s;
                _refreshSuggestions();
              });
            }),
          const SizedBox(width: 12),
          _optionLabel('Mode'),
          for (final m in StudyMode.values)
            _chip(m.label, _mode == m, () => setState(() => _mode = m)),
        ],
      ),
    );
  }

  Widget _buildComposer() {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                controller: _controller,
                focusNode: _inputFocus,
                minLines: 1,
                maxLines: 5,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _sendMessage(),
                decoration: const InputDecoration(
                  hintText: 'Ask a study question...',
                  prefixIcon: Icon(Icons.edit_outlined),
                ),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              height: 52,
              width: 52,
              child: FilledButton(
                onPressed: (_isLoading || _isChatLoading) ? null : _sendMessage,
                style: FilledButton.styleFrom(
                  padding: EdgeInsets.zero,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: _isLoading
                    ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
                    : const Icon(Icons.send_rounded),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow(this.icon, this.label);

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [Icon(icon, size: 20), const SizedBox(width: 12), Text(label)],
    );
  }
}