/// Raw HTTP response returned by the platform transport layer.
class RawApiResponse {
  const RawApiResponse({
    required this.statusCode,
    required this.body,
    this.headers = const {},
  });

  final int statusCode;
  final String body;
  final Map<String, String> headers;
}

/// Fallback transport when running outside `dart:io` platforms (e.g. Web).
Future<RawApiResponse> sendRawHttp({
  required String method,
  required Uri uri,
  Map<String, String> headers = const {},
  String? body,
  Duration timeout = const Duration(seconds: 6),
}) async {
  throw UnsupportedError('Direct dart:io HTTP transport is unavailable on this platform.');
}
