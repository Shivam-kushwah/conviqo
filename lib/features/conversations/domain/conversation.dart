import '../../../core/models/user.dart';
import '../../../core/utils/file_url.dart';
import '../../chat/domain/message.dart';

enum ConversationType { private, group }

class Conversation {
  final int id;
  final ConversationType type;
  final String? name;
  final String? imageUrl;
  final List<User> participants;
  final int unreadCount;
  final Message? lastMessage;

  final bool blocked;

  final bool blockedByOther;

  const Conversation({
    required this.id,
    required this.type,
    required this.participants,
    required this.unreadCount,
    this.name,
    this.imageUrl,
    this.lastMessage,
    this.blocked = false,
    this.blockedByOther = false,
  });

  bool get isGroup => type == ConversationType.group;

  bool get isBlockedEitherWay => blocked || blockedByOther;

  Conversation copyWith({
    int? unreadCount,
    Message? lastMessage,
    bool? blocked,
    bool? blockedByOther,
  }) => Conversation(
    id: id,
    type: type,
    name: name,
    imageUrl: imageUrl,
    participants: participants,
    unreadCount: unreadCount ?? this.unreadCount,
    lastMessage: lastMessage ?? this.lastMessage,
    blocked: blocked ?? this.blocked,
    blockedByOther: blockedByOther ?? this.blockedByOther,
  );

  User? other(int currentUserId) {
    for (final p in participants) {
      if (p.id != currentUserId) return p;
    }
    return participants.isNotEmpty ? participants.first : null;
  }

  String displayName(int currentUserId) {
    if (isGroup) return name ?? 'Group';
    return other(currentUserId)?.username ?? 'Conversation';
  }

  String? displayAvatarUrl(int currentUserId) =>
      isGroup ? imageUrl : other(currentUserId)?.profilePicUrl;

  int? avatarAttachmentId(int currentUserId) =>
      fileIdFromUrl(displayAvatarUrl(currentUserId));

  factory Conversation.fromJson(Map<String, dynamic> json) => Conversation(
    id: (json['id'] as num).toInt(),
    type: (json['type']?.toString().toUpperCase() == 'GROUP')
        ? ConversationType.group
        : ConversationType.private,
    name: json['name'] as String?,
    imageUrl: json['imageUrl'] as String?,
    participants: ((json['participants'] as List?) ?? const [])
        .map((e) => User.fromJson(e as Map<String, dynamic>))
        .toList(),
    unreadCount: ((json['unreadCount'] ?? 0) as num).toInt(),
    lastMessage: json['lastMessage'] != null
        ? Message.fromJson(json['lastMessage'] as Map<String, dynamic>)
        : null,
    blocked: (json['blocked'] ?? false) as bool,
    blockedByOther: (json['blockedByOther'] ?? false) as bool,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'type': isGroup ? 'GROUP' : 'PRIVATE',
    'name': name,
    'imageUrl': imageUrl,
    'participants': participants.map((u) => u.toJson()).toList(),
    'unreadCount': unreadCount,
    'lastMessage': lastMessage?.toJson(),
    'blocked': blocked,
    'blockedByOther': blockedByOther,
  };
}
