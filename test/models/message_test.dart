import 'package:conviqo/core/models/user.dart';
import 'package:conviqo/features/chat/domain/message.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Message.fromJson', () {
    test('parses sender, type and attachment', () {
      final m = Message.fromJson({
        'id': 90,
        'conversationId': 8,
        'sender': {'id': 6, 'username': 'alice', 'email': 'a@x.com'},
        'content': 'hi',
        'type': 'IMAGE',
        'attachment': {
          'id': 48,
          'name': 'pic.png',
          'contentType': 'image/png',
          'size': 70,
          'url': '/api/files/48'
        },
        'createdAt': '2026-06-14T18:42:17.938652Z',
      });
      expect(m.id, 90);
      expect(m.sender.username, 'alice');
      expect(m.type, MessageType.image);
      expect(m.attachment?.id, 48);
      expect(m.attachment?.sizeBytes, 70);
      expect(m.status, MessageStatus.sent);
    });
  });

  group('Message.optimistic', () {
    test('is pending with the given temp id', () {
      final m = Message.optimistic(
        tempId: -1,
        conversationId: 8,
        sender: const User(id: 6, username: 'me', email: 'me@x.com'),
        content: 'sending…',
      );
      expect(m.id, -1);
      expect(m.isPending, isTrue);
      expect(m.type, MessageType.text);
    });

    test('copyWith updates status', () {
      final m = Message.optimistic(
        tempId: -1,
        conversationId: 8,
        sender: const User(id: 6, username: 'me', email: 'me@x.com'),
        content: 'x',
      ).copyWith(status: MessageStatus.failed);
      expect(m.isFailed, isTrue);
    });
  });
}
