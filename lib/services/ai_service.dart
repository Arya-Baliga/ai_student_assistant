import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/study_options.dart';

class AiService {
  AiService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;
  static const String _url = 'https://openrouter.ai/api/v1/chat/completions';

  String _systemPrompt(Subject subject, StudyMode mode) =>
      'You are a helpful, encouraging AI student assistant. '
          'Subject: ${subject.label}. ${subject.guidance} '
          'Study mode: ${mode.label}. ${mode.instruction}';

  Stream<String> streamMessage(
      String message, {
        List<Map<String, String>>? context,
        required Subject subject,
        required StudyMode mode,
      }) async* {
    const apiKey = String.fromEnvironment('API-KEY');
    if (apiKey.isEmpty) {
      throw const AiException('Missing API key. Start the app with --dart-define=API-KEY=...');
    }

    final messages = <Map<String, String>>[
      {'role': 'system', 'content': _systemPrompt(subject, mode)},
      ...?context,
      {'role': 'user', 'content': message},
    ];

    final request = http.Request('POST', Uri.parse(_url))
      ..headers.addAll({
        'Authorization': 'Bearer $apiKey',
        'Content-Type': 'application/json',
        'Accept': 'text/event-stream',
        'HTTP-Referer': 'http://localhost',
        'X-Title': 'AI Student Assistant',
      })
      ..body = jsonEncode({
        'model': 'openrouter/free',
        'messages': messages,
        'temperature': 0.7,
        'stream': true,
      });

    final response =
    await _client.send(request).timeout(const Duration(seconds: 60));

    if (response.statusCode != 200) {
      throw AiException(_errorFor(response.statusCode));
    }

    final lines = response.stream
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .timeout(const Duration(seconds: 60));

    await for (final line in lines) {
      final trimmed = line.trim();
      // Skip blank lines and SSE comments such as ": OPENROUTER PROCESSING".
      if (!trimmed.startsWith('data:')) continue;
      final data = trimmed.substring(5).trim();
      if (data == '[DONE]') return;

      final Map<String, dynamic> json;
      try {
        json = jsonDecode(data) as Map<String, dynamic>;
      } on FormatException {
        continue;
      }

      final error = json['error'];
      if (error != null) {
        throw AiException(
          error is Map
              ? (error['message']?.toString() ?? 'The AI stopped unexpectedly.')
              : error.toString(),
        );
      }

      final choices = json['choices'] as List<dynamic>?;
      if (choices == null || choices.isEmpty) continue;
      final delta = (choices.first as Map<String, dynamic>)['delta']
      as Map<String, dynamic>?;
      final content = delta?['content'];
      if (content is String && content.isNotEmpty) yield content;
    }
  }

  String _errorFor(int status) {
    switch (status) {
      case 401:
      case 403:
        return 'AI request was rejected ($status). Check your API key.';
      case 429:
        return 'Too many requests (429). Wait a moment and try again.';
      default:
        return 'AI request failed ($status). Please try again.';
    }
  }
}
class AiException implements Exception {
  const AiException(this.message);

  final String message;

  @override
  String toString() => message;
}