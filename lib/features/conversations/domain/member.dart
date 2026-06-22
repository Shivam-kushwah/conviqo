import '../../../core/models/user.dart';

enum MemberRole { member, admin }

class Member {
  final User user;
  final MemberRole role;
  final DateTime? joinedAt;

  final int? lastReadMessageId;

  const Member({
    required this.user,
    required this.role,
    this.joinedAt,
    this.lastReadMessageId,
  });

  bool get isAdmin => role == MemberRole.admin;

  factory Member.fromJson(Map<String, dynamic> json) => Member(
    user: User.fromJson(json['user'] as Map<String, dynamic>),
    role: json['role']?.toString().toUpperCase() == 'ADMIN'
        ? MemberRole.admin
        : MemberRole.member,
    joinedAt: json['joinedAt'] != null
        ? DateTime.tryParse(json['joinedAt'].toString())?.toLocal()
        : null,
    lastReadMessageId: (json['lastReadMessageId'] as num?)?.toInt(),
  );
}
