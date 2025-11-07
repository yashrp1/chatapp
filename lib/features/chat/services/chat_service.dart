import 'package:firebase_database/firebase_database.dart';
import '../../../core/constants/app_constants.dart';
import '../models/message_model.dart';

class ChatService {
  final DatabaseReference _chatsRef = FirebaseDatabase.instance.ref(AppConstants.chatsPath);

  DatabaseReference get chatsRef => _chatsRef;

  Future<void> sendMessage({
    required String senderId,
    required String senderName,
    required String message,
  }) async {
    final newRef = _chatsRef.push();
    await newRef.set({
      'senderId': senderId,
      'senderName': senderName,
      'message': message,
      'timestamp': ServerValue.timestamp,
    });
  }

  Stream<DatabaseEvent> getMessagesStream() {
    return _chatsRef.orderByChild('timestamp').onValue;
  }
}

