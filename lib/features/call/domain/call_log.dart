enum CallDirection { incoming, outgoing }

enum CallLogStatus { answered, missed, declined, canceled }

class CallLog {
  final int? id;
  final int peerId;
  final int conversationId;
  final String peerName;
  final CallDirection direction;
  final bool video;
  final CallLogStatus status;
  final DateTime startedAt;
  final int durationSec;

  const CallLog({
    this.id,
    required this.peerId,
    required this.conversationId,
    required this.peerName,
    required this.direction,
    required this.video,
    required this.status,
    required this.startedAt,
    this.durationSec = 0,
  });

  bool get isMissed =>
      status == CallLogStatus.missed || status == CallLogStatus.declined;

  Map<String, Object?> toMap(int ownerId) => {
    if (id != null) 'id': id,
    'owner_id': ownerId,
    'peer_id': peerId,
    'conversation_id': conversationId,
    'peer_name': peerName,
    'direction': direction.name,
    'video': video ? 1 : 0,
    'status': status.name,
    'started_at': startedAt.millisecondsSinceEpoch,
    'duration_sec': durationSec,
  };

  factory CallLog.fromMap(Map<String, Object?> m) => CallLog(
    id: m['id'] as int?,
    peerId: (m['peer_id'] as int?) ?? 0,
    conversationId: (m['conversation_id'] as int?) ?? 0,
    peerName: (m['peer_name'] as String?) ?? '',
    direction: CallDirection.values.firstWhere(
      (d) => d.name == m['direction'],
      orElse: () => CallDirection.incoming,
    ),
    video: (m['video'] as int? ?? 0) == 1,
    status: CallLogStatus.values.firstWhere(
      (s) => s.name == m['status'],
      orElse: () => CallLogStatus.answered,
    ),
    startedAt: DateTime.fromMillisecondsSinceEpoch(
      (m['started_at'] as int?) ?? 0,
    ),
    durationSec: (m['duration_sec'] as int?) ?? 0,
  );
}
