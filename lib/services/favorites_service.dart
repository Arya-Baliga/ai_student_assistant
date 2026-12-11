import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class FavoriteResponse {
  const FavoriteResponse({
    required this.id,
    required this.text,
    required this.savedAt,
  });

  final String id;
  final String text;
  final DateTime savedAt;

  Map<String, dynamic> toJson() => {
    'id': id,
    'text': text,
    'savedAt': savedAt.toIso8601String(),
  };

  factory FavoriteResponse.fromJson(Map<String, dynamic> json) =>
      FavoriteResponse(
        id: json['id'] as String,
        text: json['text'] as String,
        savedAt: DateTime.parse(json['savedAt'] as String),
      );
}

class FavoritesService {
  FavoritesService(String userId) : _key = 'favorites_$userId';

  final String _key;

  Future<List<FavoriteResponse>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) return [];
    final decoded = jsonDecode(raw) as List<dynamic>;
    return [
      for (final item in decoded)
        FavoriteResponse.fromJson(item as Map<String, dynamic>),
    ];
  }

  Future<void> saveAll(List<FavoriteResponse> favorites) async {
    final prefs = await SharedPreferences.getInstance();
    final ok = await prefs.setString(
      _key,
      jsonEncode([for (final f in favorites) f.toJson()]),
    );
    if (!ok) throw Exception('Could not write favorites');
  }
}