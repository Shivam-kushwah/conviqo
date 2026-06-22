import '../../../core/network/dio_client.dart';
import '../domain/conversation.dart';
import '../domain/member.dart';

class ConversationRepository {
  final DioClient _client;

  ConversationRepository(this._client);

  Future<List<Conversation>> list() async {
    final data = await _client.get('/conversations') as List;
    return data
        .map((e) => Conversation.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<Conversation> createPrivate(int otherUserId) async {
    final data = await _client.post(
      '/conversations',
      body: {
        'type': 'PRIVATE',
        'participantIds': [otherUserId],
      },
    );
    return Conversation.fromJson(data as Map<String, dynamic>);
  }

  Future<void> markRead(int conversationId) =>
      _client.patch('/conversations/$conversationId/messages/read');

  Future<void> deleteConversation(
    int conversationId, {
    bool forEveryone = false,
  }) =>
      _client.delete('/conversations/$conversationId?forEveryone=$forEveryone');

  Future<Conversation> createGroup({
    required String name,
    required List<int> participantIds,
  }) async {
    final data = await _client.post(
      '/conversations',
      body: {'type': 'GROUP', 'name': name, 'participantIds': participantIds},
    );
    return Conversation.fromJson(data as Map<String, dynamic>);
  }

  Future<List<Member>> members(int conversationId) async {
    final data =
        await _client.get('/conversations/$conversationId/members') as List;
    return data.map((e) => Member.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<void> addMembers(int conversationId, List<int> userIds) =>
      _client.post(
        '/conversations/$conversationId/members',
        body: {'userIds': userIds},
      );

  Future<void> removeMember(int conversationId, int userId) =>
      _client.delete('/conversations/$conversationId/members/$userId');

  Future<void> leave(int conversationId) =>
      _client.delete('/conversations/$conversationId/members/me');

  Future<void> changeRole(int conversationId, int userId, MemberRole role) =>
      _client.patch(
        '/conversations/$conversationId/members/$userId/role',
        body: {'role': role == MemberRole.admin ? 'ADMIN' : 'MEMBER'},
      );

  Future<Conversation> rename(int conversationId, String name) async {
    final data = await _client.patch(
      '/conversations/$conversationId',
      body: {'name': name},
    );
    return Conversation.fromJson(data as Map<String, dynamic>);
  }

  Future<void> setIcon(int conversationId, int attachmentId) => _client.put(
    '/conversations/$conversationId/icon',
    body: {'attachmentId': attachmentId},
  );
}
