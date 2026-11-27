import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:web_socket_channel/web_socket_channel.dart';

import 'player_connection.dart';

/// A raw HTTP response, decoded where possible.
class ApiResponse {
  const ApiResponse(this.status, this.body);
  final int status;
  final Map<String, Object?> body;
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

  Future<ApiResponse> get(String path) async =>
      _decode(await _client.get(baseUri.resolve(path)));

  /// Opens a player's game socket. Throws if the server refuses it.
  Future<PlayerConnection> connect(String code, String token) async {
    final uri = baseUri
        .resolve('/tables/$code/play')
        .replace(
          scheme: baseUri.scheme == 'https' ? 'wss' : 'ws',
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
    return ApiResponse(response.statusCode, body);
  }
}
