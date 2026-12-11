import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/chat_message.dart';
import '../models/chat_summary.dart';

class ChatStorageException implements Exception {
  const ChatStorageException(this.message);

  final String message;

  @override
  String toString() => message;
}

class ChatRepository {
  ChatRepository({FirebaseFirestore? firestore, FirebaseAuth? auth})
      : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  String newId() => _firestore.collection('ids').doc().id;

  CollectionReference<Map<String, dynamic>> get _chats {
    final user = _auth.currentUser;
    if (user == null) throw const ChatStorageException('You are not signed in.');
    return _firestore.collection('users').doc(user.uid).collection('chats');
  }

  Future<T> _guard<T>(String action, Future<T> Function() run) async {
    try {
      return await run();
    } on ChatStorageException {
      rethrow;
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        throw ChatStorageException(
            'Could not $action: permission denied. Check your Firestore rules.');
      }
      if (e.code == 'unavailable') {
        throw ChatStorageException(
            'Could not $action: you appear to be offline.');
      }
      throw ChatStorageException('Could not $action (${e.code}).');
    } catch (_) {
      throw ChatStorageException('Could not $action.');
    }
  }

  Future<List<ChatSummary>> loadChats() => _guard('load your chats', () async {
    final snapshot = await _chats
        .orderBy('updatedAt', descending: true)
        .limit(50)
        .get();
    return [
      for (final doc in snapshot.docs)
        ChatSummary(
          id: doc.id,
          title: (doc.data()['title'] as String?) ?? 'Chat',
          updatedAt:
          (doc.data()['updatedAt'] as Timestamp?)?.toDate() ??
              DateTime.now(),
        ),
    ];
  });

  Future<List<ChatMessage>> loadMessages(String chatId) =>
      _guard('load this chat', () async {
        final snapshot = await _chats
            .doc(chatId)
            .collection('messages')
            .orderBy('createdAt')
            .get();
        return [
          for (final doc in snapshot.docs)
            ChatMessage(
              id: doc.id,
              text: (doc.data()['text'] as String?) ?? '',
              isUser: (doc.data()['isUser'] as bool?) ?? false,
              createdAt:
              (doc.data()['createdAt'] as Timestamp?)?.toDate() ??
                  DateTime.now(),
            ),
        ];
      });

  Future<void> saveMessage(String chatId, ChatMessage message,
      {String? title}) =>
      _guard('save the message', () async {
        final chatRef = _chats.doc(chatId);
        final now = Timestamp.now();
        final batch = _firestore.batch();
        batch.set(
          chatRef,
          {
            if (title != null) 'title': title,
            if (title != null) 'createdAt': now,
            'updatedAt': now,
          },
          SetOptions(merge: true),
        );
        batch.set(chatRef.collection('messages').doc(message.id), {
          'text': message.text,
          'isUser': message.isUser,
          'createdAt': Timestamp.fromDate(message.createdAt),
        });
        await batch.commit();
      });

  Future<void> deleteMessages(String chatId, List<String> messageIds) =>
      _guard('update the saved chat', () async {
        final messages = _chats.doc(chatId).collection('messages');
        final batch = _firestore.batch();
        for (final id in messageIds) {
          batch.delete(messages.doc(id));
        }
        await batch.commit();
      });

  Future<void> deleteChat(String chatId) =>
      _guard('delete the saved chat', () async {
        final chatRef = _chats.doc(chatId);
        while (true) {
          final snapshot =
          await chatRef.collection('messages').limit(400).get();
          if (snapshot.docs.isEmpty) break;
          final batch = _firestore.batch();
          for (final doc in snapshot.docs) {
            batch.delete(doc.reference);
          }
          await batch.commit();
        }
        await chatRef.delete();
      });
}