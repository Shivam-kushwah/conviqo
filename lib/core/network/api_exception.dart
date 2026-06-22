class ApiException implements Exception {
  final int? statusCode;
  final String message;

  final Map<String, String>? fieldErrors;

  const ApiException(this.message, {this.statusCode, this.fieldErrors});

  bool get isUnauthorized => statusCode == 401;
  bool get isForbidden => statusCode == 403;
  bool get isNotFound => statusCode == 404;
  bool get isRateLimited => statusCode == 429;
  bool get isServer => (statusCode ?? 0) >= 500;
  bool get isNetwork => statusCode == null;

  @override
  String toString() => 'ApiException($statusCode): $message';
}
