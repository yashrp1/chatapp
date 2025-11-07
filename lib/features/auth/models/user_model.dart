class UserModel {
  final String uid;
  final String email;
  final String? displayName;
  final String? name;
  final bool isAdmin;

  UserModel({
    required this.uid,
    required this.email,
    this.displayName,
    this.name,
    required this.isAdmin,
  });

  String get userName => name ?? displayName ?? email.split('@')[0];
}

