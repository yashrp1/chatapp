import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import '../../../core/constants/app_constants.dart';
import '../models/user_model.dart';

class AuthProvider with ChangeNotifier {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final DatabaseReference _usersRef = FirebaseDatabase.instance.ref(AppConstants.usersPath);

  UserModel? _currentUser;
  bool _isLoading = true;
  bool _isInitialized = false;

  UserModel? get currentUser => _currentUser;
  bool get isLoading => _isLoading;
  bool get isInitialized => _isInitialized;
  bool get isAuthenticated => _currentUser != null;

  AuthProvider() {
    _init();
  }

  Future<void> _init() async {
    _auth.authStateChanges().listen((User? firebaseUser) async {
      if (firebaseUser != null) {
        await _loadUser(firebaseUser);
      } else {
        _currentUser = null;
        _isLoading = false;
        _isInitialized = true;
        notifyListeners();
      }
    });

    // Check current user immediately
    final currentFirebaseUser = _auth.currentUser;
    if (currentFirebaseUser != null) {
      await _loadUser(currentFirebaseUser);
    } else {
      _isLoading = false;
      _isInitialized = true;
      notifyListeners();
    }
  }

  Future<void> _loadUser(User firebaseUser) async {
    try {
      await firebaseUser.reload();
      final updatedUser = _auth.currentUser;
      if (updatedUser != null) {
        final name = await _getUserName(updatedUser);
        _currentUser = UserModel(
          uid: updatedUser.uid,
          email: updatedUser.email ?? '',
          displayName: updatedUser.displayName,
          name: name,
          isAdmin: _isAdmin(updatedUser),
        );
      }
    } catch (e) {
      final name = await _getUserName(firebaseUser);
      _currentUser = UserModel(
        uid: firebaseUser.uid,
        email: firebaseUser.email ?? '',
        displayName: firebaseUser.displayName,
        name: name,
        isAdmin: _isAdmin(firebaseUser),
      );
    }
    _isLoading = false;
    _isInitialized = true;
    notifyListeners();
  }

  Future<String> _getUserName(User user) async {
    try {
      final snapshot = await _usersRef.child(user.uid).child('name').get();
      if (snapshot.exists && snapshot.value != null) {
        return snapshot.value.toString();
      }
    } catch (e) {
      // Ignore errors
    }

    if (user.displayName != null && user.displayName!.isNotEmpty) {
      return user.displayName!;
    }

    return user.email?.split('@')[0] ?? 'User';
  }

  bool _isAdmin(User user) {
    return user.email?.toLowerCase() == AppConstants.adminEmail.toLowerCase();
  }

  Future<void> signOut() async {
    await _auth.signOut();
    _currentUser = null;
    notifyListeners();
  }
}

