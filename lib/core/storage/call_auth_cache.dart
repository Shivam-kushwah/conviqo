import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../config/app_config.dart';

class CallAuthCache {
  CallAuthCache._();

  static const _fileName = 'conviqo_call_auth.json';

  static Future<File> _file() async {
    final dir = await getApplicationSupportDirectory();
    return File('${dir.path}/$_fileName');
  }

  static Future<void> save(String accessToken) async {
    try {
      final f = await _file();
      await f.writeAsString(
        jsonEncode({'token': accessToken, 'apiBaseUrl': AppConfig.apiBaseUrl}),
      );
    } catch (e) {
      debugPrint('[call-auth] mirror failed: $e');
    }
  }

  static Future<void> clear() async {
    try {
      final f = await _file();
      if (await f.exists()) await f.delete();
    } catch (_) {}
  }
}
