import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../../core/network/dio_client.dart';
import '../../chat/domain/message.dart';

class FileRepository {
  final DioClient _client;

  FileRepository(this._client);

  Future<Attachment> upload(String path, {String? filename}) async {
    final form = FormData.fromMap({
      'file': await MultipartFile.fromFile(path, filename: filename),
    });
    final data = await _client.postMultipart('/files', form);
    return Attachment.fromJson(data as Map<String, dynamic>);
  }

  Future<Uint8List> bytes(int attachmentId) =>
      _client.getBytes('/files/$attachmentId');
}
