import 'package:conviqo/core/utils/file_url.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('fileIdFromUrl', () {
    test('parses the id from an /api/files/{id} url', () {
      expect(fileIdFromUrl('/api/files/48'), 48);
      expect(fileIdFromUrl('http://host:8080/api/files/7'), 7);
    });

    test('returns null for null or non-matching input', () {
      expect(fileIdFromUrl(null), isNull);
      expect(fileIdFromUrl('/api/users/3'), isNull);
      expect(fileIdFromUrl('nonsense'), isNull);
    });
  });
}
