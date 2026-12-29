import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Raw HTTP response returned by the native `dart:io` transport layer.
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

/// Zero-dependency native HTTP transport for Android, iOS, and desktop.
Future<RawApiResponse> sendRawHttp({
  required String method,
  required Uri uri,
  Map<String, String> headers = const {},
  String? body,
  Duration timeout = const Duration(seconds: 6),
}) async {
  final client = HttpClient()..connectionTimeout = timeout;
  try {
    final req = await client.openUrl(method, uri).timeout(timeout);
    headers.forEach((k, v) => req.headers.set(k, v));
    req.headers.set(HttpHeaders.acceptHeader, 'application/json');
    req.headers.set(HttpHeaders.acceptEncodingHeader, 'gzip');
    if (body != null && body.isNotEmpty) {
      final encoded = utf8.encode(body);
      req.headers.set(HttpHeaders.contentTypeHeader, 'application/json');
      req.contentLength = encoded.length;
      req.add(encoded);
    }
    final res = await req.close().timeout(timeout);
    final decoded = await utf8.decoder.bind(res).join().timeout(timeout);
    final outHeaders = <String, String>{};
    res.headers.forEach((name, values) {
      if (values.isNotEmpty) outHeaders[name.toLowerCase()] = values.first;
    });
    return RawApiResponse(
      statusCode: res.statusCode,
      body: decoded,
      headers: outHeaders,
    );
  } finally {
    client.close(force: true);
  }
}
