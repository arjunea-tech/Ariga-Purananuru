import 'package:dio/dio.dart';

/// A user-facing error built from a failed API call.
///
/// Laravel returns validation errors as
/// `{ "message": "...", "errors": { "field": ["msg", ...] } }`.
/// [fieldErrors] keeps the first message per field so forms can show it under
/// the right input; [message] is the best single message for a banner.
class ApiException implements Exception {
  ApiException(this.message, {this.statusCode, this.fieldErrors = const {}});

  final String message;
  final int? statusCode;
  final Map<String, String> fieldErrors;

  factory ApiException.fromDio(DioException e) {
    final response = e.response;
    if (response == null) {
      return ApiException('Unable to connect to the server. Check your connection and try again.');
    }

    final data = response.data;
    if (data is Map) {
      final fields = <String, String>{};
      final errors = data['errors'];
      if (errors is Map) {
        errors.forEach((key, value) {
          if (value is List && value.isNotEmpty) fields[key.toString()] = value.first.toString();
        });
      }
      final message = data['message'] ?? data['error'];
      if (fields.isNotEmpty || (message is String && message.isNotEmpty)) {
        return ApiException(
          fields.isNotEmpty ? fields.values.first : message as String,
          statusCode: response.statusCode,
          fieldErrors: fields,
        );
      }
    }
    return ApiException(
      'Server error (HTTP ${response.statusCode}). Please try again later.',
      statusCode: response.statusCode,
    );
  }

  @override
  String toString() => message;
}
