import 'dart:io';

import 'http_poster.interface.dart';

/// Posts with `dart:io`'s [HttpClient]; any failure to reach the service is
/// status 0.
class IoHttpPoster implements IHttpPoster {
  IoHttpPoster(this._client);

  final HttpClient _client;

  @override
  Future<int> post(Uri url, Map<String, String> headers, String body) async {
    try {
      final request = await _client.postUrl(url);
      headers.forEach(request.headers.set);
      request.write(body);
      final response = await request.close();
      await response.drain<void>();
      return response.statusCode;
    } on IOException {
      return 0;
    }
  }
}
