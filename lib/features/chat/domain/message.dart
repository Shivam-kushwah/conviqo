import '../../../core/models/user.dart';

enum MessageType { text, image, file, system, unknown }

enum MessageStatus { sending, sent, failed }

class Attachment {
  final int id;
  final String name;
  final String? contentType;
  final int sizeBytes;
  final String? url;

  const Attachment({
    required this.id,
    required this.name,
    this.contentType,
    this.sizeBytes = 0,
    this.url,
  });

  factory Attachment.fromJson(Map<String, dynamic> json) => Attachment(
    id: (json['id'] as num).toInt(),
    name: (json['name'] ?? json['originalName'] ?? '') as String,
    contentType: json['contentType'] as String?,
    sizeBytes: ((json['size'] ?? json['sizeBytes'] ?? 0) as num).toInt(),
    url: json['url'] as String?,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'contentType': contentType,
    'sizeBytes': sizeBytes,
    'url': url,
  };
}

class Message {
  final int id;
  final int conversationId;
  final User sender;
  final String content;
  final MessageType type;
  final Attachment? attachment;
  final DateTime createdAt;
  final MessageStatus status;

  final bool deleted;

  const Message({
    required this.id,
    required this.conversationId,
    required this.sender,
    required this.content,
    required this.type,
    required this.createdAt,
    this.attachment,
    this.status = MessageStatus.sent,
    this.deleted = false,
  });

  bool get isSystem => type == MessageType.system;
  bool get isPending => status == MessageStatus.sending;
  bool get isFailed => status == MessageStatus.failed;

  Message copyWith({MessageStatus? status, bool? deleted}) => Message(
    id: id,
    conversationId: conversationId,
    sender: sender,
    content: content,
    type: type,
    attachment: attachment,
    createdAt: createdAt,
    status: status ?? this.status,
    deleted: deleted ?? this.deleted,
  );

  factory Message.optimistic({
    required int tempId,
    required int conversationId,
    required User sender,
    required String content,
  }) => Message(
    id: tempId,
    conversationId: conversationId,
    sender: sender,
    content: content,
    type: MessageType.text,
    createdAt: DateTime.now(),
    status: MessageStatus.sending,
  );

  factory Message.fromJson(Map<String, dynamic> json) => Message(
    id: (json['id'] as num).toInt(),
    conversationId: (json['conversationId'] as num).toInt(),
    sender: User.fromJson(json['sender'] as Map<String, dynamic>),
    content: (json['content'] ?? '') as String,
    type: _type(json['type']),
    attachment: json['attachment'] != null
        ? Attachment.fromJson(json['attachment'] as Map<String, dynamic>)
        : null,
    createdAt:
        DateTime.tryParse(json['createdAt']?.toString() ?? '')?.toLocal() ??
        DateTime.now(),
    deleted: (json['deleted'] ?? false) as bool,
  );

  static MessageType _type(dynamic v) => switch (v?.toString().toUpperCase()) {
    'TEXT' => MessageType.text,
    'IMAGE' => MessageType.image,
    'FILE' => MessageType.file,
    'SYSTEM' => MessageType.system,
    _ => MessageType.unknown,
  };

  static String _typeName(MessageType t) => switch (t) {
    MessageType.text => 'TEXT',
    MessageType.image => 'IMAGE',
    MessageType.file => 'FILE',
    MessageType.system => 'SYSTEM',
    MessageType.unknown => 'TEXT',
  };

  Map<String, dynamic> toJson() => {
    'id': id,
    'conversationId': conversationId,
    'sender': sender.toJson(),
    'content': content,
    'type': _typeName(type),
    'attachment': attachment?.toJson(),
    'createdAt': createdAt.toUtc().toIso8601String(),
    'deleted': deleted,
  };
}
