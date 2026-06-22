import 'api_exception.dart';

class ApiEnvelope {
  final bool success;
  final String message;
  final dynamic data;

  const ApiEnvelope({
    required this.success,
    required this.message,
    required this.data,
  });

  factory ApiEnvelope.fromJson(Map<String, dynamic> json) => ApiEnvelope(
    success: json['success'] == true,
    message: (json['message'] ?? '') as String,
    data: json['data'],
  );

  dynamic unwrap(int? statusCode) {
    if (success) return data;
    Map<String, String>? fieldErrors;
    if (data is Map) {
      fieldErrors = (data as Map).map(
        (k, v) => MapEntry(k.toString(), v.toString()),
      );
    }
    throw ApiException(
      message.isEmpty ? 'Request failed' : message,
      statusCode: statusCode,
      fieldErrors: fieldErrors,
    );
  }
}
