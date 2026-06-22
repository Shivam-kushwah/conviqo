enum UserRole { user, admin, unknown }

enum UserStatus { online, offline, unknown }

class User {
  final int id;
  final String username;
  final String email;
  final String? profilePicUrl;
  final String? bio;
  final UserRole role;
  final UserStatus status;
  final DateTime? lastSeen;
  final bool notificationsEnabled;
  final bool emailVerified;

  const User({
    required this.id,
    required this.username,
    required this.email,
    this.profilePicUrl,
    this.bio,
    this.role = UserRole.user,
    this.status = UserStatus.offline,
    this.lastSeen,
    this.notificationsEnabled = true,
    this.emailVerified = false,
  });

  factory User.fromJson(Map<String, dynamic> json) => User(
    id: (json['id'] as num).toInt(),
    username: (json['username'] ?? '') as String,
    email: (json['email'] ?? '') as String,
    profilePicUrl: json['profilePicUrl'] as String?,
    bio: json['bio'] as String?,
    role: _role(json['role']),
    status: _status(json['status']),
    lastSeen: json['lastSeen'] != null
        ? DateTime.tryParse(json['lastSeen'].toString())?.toLocal()
        : null,
    notificationsEnabled: (json['notificationsEnabled'] ?? true) as bool,
    emailVerified: (json['emailVerified'] ?? false) as bool,
  );

  static UserRole _role(dynamic v) => switch (v?.toString().toUpperCase()) {
    'ADMIN' => UserRole.admin,
    'USER' => UserRole.user,
    _ => UserRole.unknown,
  };

  static UserStatus _status(dynamic v) => switch (v?.toString().toUpperCase()) {
    'ONLINE' => UserStatus.online,
    'OFFLINE' => UserStatus.offline,
    _ => UserStatus.unknown,
  };

  Map<String, dynamic> toJson() => {
    'id': id,
    'username': username,
    'email': email,
    'profilePicUrl': profilePicUrl,
    'bio': bio,
    'role': switch (role) {
      UserRole.admin => 'ADMIN',
      _ => 'USER',
    },
    'status': switch (status) {
      UserStatus.online => 'ONLINE',
      _ => 'OFFLINE',
    },
    'lastSeen': lastSeen?.toUtc().toIso8601String(),
    'notificationsEnabled': notificationsEnabled,
    'emailVerified': emailVerified,
  };
}
