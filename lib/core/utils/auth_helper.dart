import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';

class AuthHelper {
  static const String adminEmail = 'admin@chat.com';
  static const String adminPassword = 'admin@123';

  static bool isAdmin(User? user) {
    return user?.email?.toLowerCase() == adminEmail.toLowerCase();
  }

  static String getUserDisplayName(User user) {
    return user.displayName ?? user.email?.split('@')[0] ?? 'User';
  }

  // Get user name from Firebase Database (primary source) or fallback to Auth displayName
  static Future<String> getUserName(User user) async {
    try {
      final usersRef = FirebaseDatabase.instance.ref('users').child(user.uid);
      final snapshot = await usersRef.child('name').get();
      if (snapshot.exists && snapshot.value != null) {
        return snapshot.value.toString();
      }
    } catch (e) {
      print('Error getting name from database: $e');
    }
    
    // Fallback to Firebase Auth displayName
    if (user.displayName != null && user.displayName!.isNotEmpty) {
      return user.displayName!;
    }
    
    // Final fallback to email username
    return user.email?.split('@')[0] ?? 'User';
  }

  // Admin account is created using the server-side script in scripts/create_admin.js
  // This ensures security and proper account setup
  // To create admin account, run: cd scripts && npm install && npm run create-admin
}

