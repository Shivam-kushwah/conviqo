import 'package:conviqo/features/conversations/domain/conversation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const me = 9;

  Map<String, dynamic> userJson(int id, String name) =>
      {'id': id, 'username': name, 'email': '$name@x.com'};

  group('Conversation.fromJson', () {
    test('private: display name is the other participant', () {
      final c = Conversation.fromJson({
        'id': 8,
        'type': 'PRIVATE',
        'participants': [userJson(9, 'me'), userJson(10, 'bob')],
        'unreadCount': 2,
      });
      expect(c.isGroup, isFalse);
      expect(c.displayName(me), 'bob');
      expect(c.other(me)?.id, 10);
      expect(c.unreadCount, 2);
    });

    test('group: display name is the group name; icon id parsed from url', () {
      final c = Conversation.fromJson({
        'id': 11,
        'type': 'GROUP',
        'name': 'Project Apollo',
        'imageUrl': '/api/files/5',
        'participants': [userJson(9, 'me'), userJson(10, 'bob')],
        'unreadCount': 0,
      });
      expect(c.isGroup, isTrue);
      expect(c.displayName(me), 'Project Apollo');
      expect(c.avatarAttachmentId(me), 5);
    });

    test('parses lastMessage when present', () {
      final c = Conversation.fromJson({
        'id': 8,
        'type': 'PRIVATE',
        'participants': [userJson(9, 'me'), userJson(10, 'bob')],
        'unreadCount': 1,
        'lastMessage': {
          'id': 99,
          'conversationId': 8,
          'sender': userJson(10, 'bob'),
          'content': 'kesa h',
          'type': 'TEXT',
          'createdAt': '2026-06-15T05:10:54.951693Z',
        },
      });
      expect(c.lastMessage?.content, 'kesa h');
    });

    test('copyWith zeroes unread', () {
      final c = Conversation.fromJson({
        'id': 8,
        'type': 'PRIVATE',
        'participants': [userJson(9, 'me')],
        'unreadCount': 5,
      });
      expect(c.copyWith(unreadCount: 0).unreadCount, 0);
    });
  });
}
