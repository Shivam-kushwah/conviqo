import '../../../core/models/page.dart';
import '../../../core/network/dio_client.dart';
import '../domain/message.dart';

class MessageRepository {
  final DioClient _client;

  MessageRepository(this._client);

  Future<Page<Message>> history(
    int conversationId, {
    int page = 0,
    int size = 20,
  }) async {
    final data =
        await _client.get(
              '/conversations/$conversationId/messages',
              query: {'page': page, 'size': size},
            )
            as Map<String, dynamic>;
    return Page.fromJson(data, Message.fromJson);
  }

  Future<Message> send(
    int conversationId, {
    String? content,
    int? attachmentId,
  }) async {
    final data = await _client.post(
      '/conversations/$conversationId/messages',
      body: {
        if (content != null) 'content': content,
        if (attachmentId != null) 'attachmentId': attachmentId,
      },
    );
    return Message.fromJson(data as Map<String, dynamic>);
  }

  Future<void> delete(
    int conversationId,
    int messageId, {
    bool forEveryone = false,
  }) => _client.delete(
    '/conversations/$conversationId/messages/$messageId?forEveryone=$forEveryone',
  );
}
