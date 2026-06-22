import '../../../core/models/user.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/network/dio_client.dart';

class UserRepository {
  final DioClient _client;

  UserRepository(this._client);

  Future<List<User>> search(String query) async {
    final q = query.trim();
    if (q.isEmpty) return const [];
    try {
      final data = await _client.get('/users/search', query: {'query': q});
      if (data == null) return const [];
      return [User.fromJson(data as Map<String, dynamic>)];
    } on ApiException catch (e) {
      if (e.isNotFound) return const [];
      rethrow;
    }
  }

  Future<void> block(int userId) => _client.post('/users/$userId/block');

  Future<void> unblock(int userId) => _client.delete('/users/$userId/block');

  Future<List<User>> blocked() async {
    final data = await _client.get('/users/me/blocked') as List;
    return data.map((e) => User.fromJson(e as Map<String, dynamic>)).toList();
  }
}
