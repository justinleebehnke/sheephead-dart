import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:web_socket_channel/web_socket_channel.dart';

import 'player_connection.dart';

/// A raw HTTP response, decoded where possible.
class ApiResponse {
  const ApiResponse(this.status, this.body, [this.headers = const {}]);
  final int status;
  final Map<String, Object?> body;
  final Map<String, String> headers;
}

/// The protocol driver: the only layer that knows the system is reached over
/// HTTP and WebSockets. It speaks JSON and nothing else.
class ServerDriver {
  ServerDriver(this.baseUri);

  final Uri baseUri;
  final _client = http.Client();

  Future<ApiResponse> post(String path, Map<String, Object?> body) async {
    final response = await _client.post(
      baseUri.resolve(path),
      headers: {'content-type': 'application/json'},
      body: jsonEncode(body),
    );
    return _decode(response);
  }

  Future<ApiResponse> postRaw(String path, String body) async {
    final response = await _client.post(baseUri.resolve(path), body: body);
    return _decode(response);
  }

  /// A browser's CORS preflight, as sent before a cross-site request.
  Future<ApiResponse> preflight(String path, {required String origin}) async {
    final request = http.Request('OPTIONS', baseUri.resolve(path))
      ..headers.addAll({
        'origin': origin,
        'access-control-request-method': 'POST',
        'access-control-request-headers': 'content-type',
      });
    return _decode(await http.Response.fromStream(await _client.send(request)));
  }

  /// A cross-site POST, as a browser at [origin] would send it.
  Future<ApiResponse> postFrom(
    String origin,
    String path,
    Map<String, Object?> body,
  ) async {
    final response = await _client.post(
      baseUri.resolve(path),
      headers: {'content-type': 'application/json', 'origin': origin},
      body: jsonEncode(body),
    );
    return _decode(response);
  }

  Future<ApiResponse> get(String path) async =>
      _decode(await _client.get(baseUri.resolve(path)));

  /// Opens a player's game socket. Throws if the server refuses it.
  Future<PlayerConnection> connect(String code, String token) async {
    // Spell the port out: changing only the scheme would lose the default
    // HTTPS port and connect to port 0.
    final uri = Uri(
      scheme: baseUri.scheme == 'https' ? 'wss' : 'ws',
      host: baseUri.host,
      port: baseUri.port,
      path: '/tables/$code/play',
      queryParameters: {'token': token},
    );
    final channel = WebSocketChannel.connect(uri);
    await channel.ready;
    return PlayerConnection(channel);
  }

  void close() => _client.close();

  ApiResponse _decode(http.Response response) {
    Map<String, Object?> body;
    try {
      final decoded = jsonDecode(response.body);
      body = decoded is Map<String, Object?> ? decoded : {'value': decoded};
    } on FormatException {
      body = {'raw': response.body};
    }
    return ApiResponse(response.statusCode, body, response.headers);
  }
}
