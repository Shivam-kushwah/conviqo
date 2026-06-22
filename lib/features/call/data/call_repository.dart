import '../../../core/network/dio_client.dart';

class CallRepository {
  final DioClient _client;

  CallRepository(this._client);

  Future<void> signal(
    int conversationId, {
    required String type,
    String? callId,
  }) => _client.post(
    '/calls/$conversationId/signal',
    body: {'type': type, if (callId != null) 'callId': callId},
  );
}
