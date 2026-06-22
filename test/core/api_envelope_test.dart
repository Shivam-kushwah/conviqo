import 'package:conviqo/core/network/api_envelope.dart';
import 'package:conviqo/core/network/api_exception.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ApiEnvelope', () {
    test('unwrap returns data on success', () {
      final env = ApiEnvelope.fromJson({
        'success': true,
        'message': 'ok',
        'data': {'id': 1},
      });
      expect(env.unwrap(200), {'id': 1});
    });

    test('unwrap throws ApiException with message on failure', () {
      final env = ApiEnvelope.fromJson({
        'success': false,
        'message': 'Username is already taken',
        'data': null,
      });
      expect(
        () => env.unwrap(400),
        throwsA(isA<ApiException>().having(
            (e) => e.message, 'message', 'Username is already taken')),
      );
    });

    test('unwrap surfaces validation field errors from data map', () {
      final env = ApiEnvelope.fromJson({
        'success': false,
        'message': 'Validation failed',
        'data': {'email': 'must not be blank'},
      });
      try {
        env.unwrap(400);
        fail('should have thrown');
      } on ApiException catch (e) {
        expect(e.fieldErrors?['email'], 'must not be blank');
      }
    });
  });

  group('ApiException flags', () {
    test('maps status codes', () {
      expect(const ApiException('x', statusCode: 401).isUnauthorized, isTrue);
      expect(const ApiException('x', statusCode: 404).isNotFound, isTrue);
      expect(const ApiException('x', statusCode: 429).isRateLimited, isTrue);
      expect(const ApiException('x', statusCode: 500).isServer, isTrue);
      expect(const ApiException('x').isNetwork, isTrue);
    });
  });
}
