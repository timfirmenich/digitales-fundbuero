const minPasswordLength = 12;

enum UserRole {
  member('Mitglied'),
  admin('Admin');

  const UserRole(this.label);
  final String label;
}

class UserAccount {
  const UserAccount({
    required this.id,
    required this.username,
    required this.displayName,
    required this.role,
    required this.isActive,
  });
  final int id;
  final String username;
  final String displayName;
  final UserRole role;
  final bool isActive;
  bool get isAdmin => role == UserRole.admin;

  factory UserAccount.fromJson(Map<String, dynamic> data) => UserAccount(
    id: data['id'] as int,
    username: data['username'] as String,
    displayName: data['displayName'] as String,
    role: UserRole.values.byName(data['role'] as String),
    isActive: data['isActive'] as bool,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'username': username,
    'displayName': displayName,
    'role': role.name,
    'isActive': isActive,
  };
}

class AuthSession {
  const AuthSession({
    required this.token,
    required this.user,
    required this.expiresAt,
  });
  final String token;
  final UserAccount user;
  final DateTime expiresAt;

  factory AuthSession.fromJson(Map<String, dynamic> data) => AuthSession(
    token: data['token'] as String,
    user: UserAccount.fromJson(data['user'] as Map<String, dynamic>),
    expiresAt: DateTime.parse(data['expiresAt'] as String),
  );

  Map<String, dynamic> toJson() => {
    'token': token,
    'user': user.toJson(),
    'expiresAt': expiresAt.toIso8601String(),
  };
}
