class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.text,
    required this.isUser,
    required this.createdAt,
    this.isStreaming = false,
    this.hasFailed = false,
  });

  final String id;
  final String text;
  final bool isUser;
  final DateTime createdAt;

  final bool isStreaming;

  final bool hasFailed;

  ChatMessage copyWith({
    String? text,
    DateTime? createdAt,
    bool? isStreaming,
    bool? hasFailed,
  }) {
    return ChatMessage(
      id: id,
      text: text ?? this.text,
      isUser: isUser,
      createdAt: createdAt ?? this.createdAt,
      isStreaming: isStreaming ?? this.isStreaming,
      hasFailed: hasFailed ?? this.hasFailed,
    );
  }
}