import 'package:flutter/foundation.dart';
import '../models/message_model.dart';
import '../services/chat_service.dart';

class ChatProvider with ChangeNotifier {
  final ChatService _chatService = ChatService();
  final List<MessageModel> _messages = [];

  List<MessageModel> get messages => _messages;

  ChatProvider() {
    _init();
  }

  void _init() {
    _chatService.getMessagesStream().listen((event) {
      final val = event.snapshot.value;
      if (val is Map) {
        _messages.clear();
        val.forEach((key, value) {
          if (value is Map) {
            _messages.add(MessageModel.fromMap(Map<String, dynamic>.from(value), key.toString()));
          }
        });
        _messages.sort((a, b) => a.timestamp.compareTo(b.timestamp));
        notifyListeners();
      }
    });
  }

  Future<void> sendMessage({
    required String senderId,
    required String senderName,
    required String message,
  }) async {
    await _chatService.sendMessage(
      senderId: senderId,
      senderName: senderName,
      message: message,
    );
  }
}

