import '../../../core/network/dio_client.dart';

class DeviceRepository {
  final DioClient _client;

  DeviceRepository(this._client);

  Future<void> register(String token, String platform) =>
      _client.post('/devices', body: {'token': token, 'platform': platform});

  Future<void> unregister(String token) => _client.delete('/devices/$token');

  Future<Map<String, dynamic>> testPush() async {
    final data = await _client.post('/devices/test-push');
    return (data as Map).cast<String, dynamic>();
  }
}
