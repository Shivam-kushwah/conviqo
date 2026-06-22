import '../core/models/user.dart';

class ReadReceipt {
  final int conversationId;
  final int userId;
  final String username;
  final int lastReadMessageId;

  const ReadReceipt({
    required this.conversationId,
    required this.userId,
    required this.username,
    required this.lastReadMessageId,
  });

  factory ReadReceipt.fromJson(Map<String, dynamic> j) => ReadReceipt(
    conversationId: (j['conversationId'] as num).toInt(),
    userId: (j['userId'] as num).toInt(),
    username: (j['username'] ?? '') as String,
    lastReadMessageId: ((j['lastReadMessageId'] ?? 0) as num).toInt(),
  );
}

class TypingEvent {
  final int conversationId;
  final int userId;
  final String username;
  final bool typing;

  const TypingEvent({
    required this.conversationId,
    required this.userId,
    required this.username,
    required this.typing,
  });

  factory TypingEvent.fromJson(Map<String, dynamic> j) => TypingEvent(
    conversationId: (j['conversationId'] as num).toInt(),
    userId: (j['userId'] as num).toInt(),
    username: (j['username'] ?? '') as String,
    typing: (j['typing'] ?? false) as bool,
  );
}

class PresenceEvent {
  final int userId;
  final String username;
  final UserStatus status;
  final DateTime? lastSeen;

  const PresenceEvent({
    required this.userId,
    required this.username,
    required this.status,
    this.lastSeen,
  });

  bool get isOnline => status == UserStatus.online;

  factory PresenceEvent.fromJson(Map<String, dynamic> j) => PresenceEvent(
    userId: (j['userId'] as num).toInt(),
    username: (j['username'] ?? '') as String,
    status: j['status']?.toString().toUpperCase() == 'ONLINE'
        ? UserStatus.online
        : UserStatus.offline,
    lastSeen: j['lastSeen'] != null
        ? DateTime.tryParse(j['lastSeen'].toString())?.toLocal()
        : null,
  );
}

class GroupEvent {
  final int conversationId;
  final String type;
  final String message;

  const GroupEvent({
    required this.conversationId,
    required this.type,
    required this.message,
  });

  factory GroupEvent.fromJson(Map<String, dynamic> j) => GroupEvent(
    conversationId: (j['conversationId'] as num).toInt(),
    type: (j['type'] ?? '') as String,
    message: (j['message'] ?? '') as String,
  );
}

class MessageDeletedEvent {
  final int conversationId;
  final int messageId;

  const MessageDeletedEvent({
    required this.conversationId,
    required this.messageId,
  });

  factory MessageDeletedEvent.fromJson(Map<String, dynamic> j) =>
      MessageDeletedEvent(
        conversationId: (j['conversationId'] as num).toInt(),
        messageId: (j['messageId'] as num).toInt(),
      );
}

class CallSignal {
  final String type;
  final String callId;
  final int conversationId;
  final int fromUserId;
  final String fromUsername;
  final String? sdp;
  final String? candidate;
  final String? sdpMid;
  final int? sdpMLineIndex;
  final bool video;

  const CallSignal({
    required this.type,
    required this.callId,
    required this.conversationId,
    required this.fromUserId,
    required this.fromUsername,
    this.sdp,
    this.candidate,
    this.sdpMid,
    this.sdpMLineIndex,
    this.video = false,
  });

  factory CallSignal.fromJson(Map<String, dynamic> j) => CallSignal(
    type: (j['type'] ?? '') as String,
    callId: (j['callId'] ?? '') as String,
    conversationId: (j['conversationId'] as num?)?.toInt() ?? 0,
    fromUserId: (j['fromUserId'] as num?)?.toInt() ?? 0,
    fromUsername: (j['fromUsername'] ?? '') as String,
    sdp: j['sdp'] as String?,
    candidate: j['candidate'] as String?,
    sdpMid: j['sdpMid'] as String?,
    sdpMLineIndex: (j['sdpMLineIndex'] as num?)?.toInt(),
    video: (j['video'] ?? false) as bool,
  );
}

class WsError {
  final String destination;
  final String message;
  const WsError(this.destination, this.message);

  factory WsError.fromJson(Map<String, dynamic> j) => WsError(
    (j['destination'] ?? '') as String,
    (j['message'] ?? 'Action failed') as String,
  );
}
