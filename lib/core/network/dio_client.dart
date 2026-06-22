import 'dart:math';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../config/app_config.dart';
import '../storage/token_storage.dart';
import 'api_envelope.dart';
import 'api_exception.dart';

class DioClient {
  final Dio dio;
  final TokenStorage _tokens;

  Future<bool> Function()? onRefresh;

  void Function()? onSessionExpired;

  Future<bool>? _refreshInFlight;

  DioClient(this._tokens) : dio = Dio() {
    dio.options
      ..baseUrl = AppConfig.apiBaseUrl
      ..connectTimeout = AppConfig.connectTimeout
      ..receiveTimeout = AppConfig.receiveTimeout
      ..headers['Content-Type'] = 'application/json';

    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await _tokens.accessToken;
          if (token != null) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          options.headers['X-Request-Id'] = _requestId();
          handler.next(options);
        },
        onError: (e, handler) async {
          final req = e.requestOptions;
          final isAuthEndpoint = req.path.contains('/auth/');
          final alreadyRetried = req.extra['__retried'] == true;

          final canRecover =
              e.response?.statusCode == 401 &&
              !isAuthEndpoint &&
              !alreadyRetried &&
              onRefresh != null;

          if (canRecover) {
            final refreshed = await _refresh();
            if (refreshed) {
              try {
                req.extra['__retried'] = true;
                final retried = await dio.fetch(req);
                return handler.resolve(retried);
              } on DioException catch (retryErr) {
                return handler.next(retryErr);
              }
            }
            onSessionExpired?.call();
          }
          handler.next(e);
        },
      ),
    );
  }

  Future<bool> _refresh() => _refreshInFlight ??= onRefresh!().whenComplete(() {
    _refreshInFlight = null;
  });

  static final _rng = Random();
  static String _requestId() =>
      'cli-${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}-${_rng.nextInt(1 << 32).toRadixString(36)}';

  Future<dynamic> get(String path, {Map<String, dynamic>? query}) =>
      _send(() => dio.get(path, queryParameters: query));

  Future<dynamic> post(String path, {Object? body}) =>
      _send(() => dio.post(path, data: body));

  Future<dynamic> put(String path, {Object? body}) =>
      _send(() => dio.put(path, data: body));

  Future<dynamic> patch(String path, {Object? body}) =>
      _send(() => dio.patch(path, data: body));

  Future<dynamic> delete(String path, {Object? body}) =>
      _send(() => dio.delete(path, data: body));

  Future<dynamic> postMultipart(String path, FormData form) =>
      _send(() => dio.post(path, data: form));

  Future<Uint8List> getBytes(String path) async {
    try {
      final res = await dio.get<List<int>>(
        path,
        options: Options(responseType: ResponseType.bytes),
      );
      return Uint8List.fromList(res.data ?? const []);
    } on DioException catch (e) {
      throw ApiException(_messageFor(e), statusCode: e.response?.statusCode);
    }
  }

  Future<dynamic> _send(Future<Response> Function() request) async {
    try {
      final res = await request();
      final data = res.data;
      if (data is Map<String, dynamic> && data.containsKey('success')) {
        return ApiEnvelope.fromJson(data).unwrap(res.statusCode);
      }
      return data;
    } on DioException catch (e) {
      final res = e.response;
      if (res?.data is Map<String, dynamic> &&
          (res!.data as Map).containsKey('success')) {
        return ApiEnvelope.fromJson(
          res.data as Map<String, dynamic>,
        ).unwrap(res.statusCode);
      }
      throw ApiException(_messageFor(e), statusCode: res?.statusCode);
    }
  }

  String _messageFor(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.sendTimeout:
        return 'The connection timed out. Please try again.';
      case DioExceptionType.connectionError:
        return 'Unable to reach the server. Check your connection.';
      default:
        return e.response?.statusMessage ?? 'Something went wrong.';
    }
  }
}
