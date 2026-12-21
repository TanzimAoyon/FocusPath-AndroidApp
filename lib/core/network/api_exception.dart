/// Typed exception surfaced by FocusPath API calls.
class ApiException implements Exception {
  const ApiException(
    this.message, {
    this.statusCode,
    this.details,
  });

  final String message;
  final int? statusCode;
  final String? details;

  bool get isUnauthorized => statusCode == 401;

  @override
  String toString() => message;
}
