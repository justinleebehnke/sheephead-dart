import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:sheephead_protocol/sheephead_protocol.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import 'game_client.interface.dart';
import 'remote_game_client.dart';
import 'server_lobby.interface.dart';

class HttpServerLobby implements IServerLobby {
  const HttpServerLobby(this._server, this._codec, {required String aiKind})
    : _aiKind = aiKind;

  final Uri _server;
  final IProtocolCodec _codec;
  final String _aiKind;

  @override
  Future<String> openTable({
    required int rounds,
    required List<int> aiSeats,
  }) async {
    final body = await _post('/tables', {
      'rounds': rounds,
      'aiSeats': {for (final seat in aiSeats) '$seat': _aiKind},
    }, expected: 201);
    return body['code']! as String;
  }

  @override
  Future<SeatTicketDto> join(String code, String name) async {
    final body = await _post('/tables/$code/seats', {
      'name': name,
    }, expected: 201);
    return SeatTicketDto(
      seat: body['seat']! as int,
      token: body['token']! as String,
    );
  }

  @override
  Future<IGameClient> connect(String code, String token) async {
    final uri = _server
        .resolve('/tables/$code/play')
        .replace(
          scheme: _server.scheme == 'https' ? 'wss' : 'ws',
          queryParameters: {'token': token},
        );
    final channel = WebSocketChannel.connect(uri);
    try {
      await channel.ready;
    } on Object {
      throw const LobbyException('The server refused the connection.');
    }
    final messages = channel.stream.asBroadcastStream();
    // The server greets every connection with the table as it stands.
    final first = await messages
        .map((m) => jsonDecode(m as String))
        .firstWhere((m) => m is Map && m['type'] == 'view');
    return RemoteGameClient(
      messages,
      channel.sink.add,
      _codec,
      firstView: _codec.decodeView((first as Map)['view'])!,
    );
  }

  Future<Map<String, Object?>> _post(
    String path,
    Map<String, Object?> body, {
    required int expected,
  }) async {
    final http.Response response;
    try {
      response = await http.post(
        _server.resolve(path),
        headers: {'content-type': 'application/json'},
        body: jsonEncode(body),
      );
    } on Object {
      throw LobbyException('Could not reach the server at $_server.');
    }
    final decoded = jsonDecode(response.body) as Map<String, Object?>;
    if (response.statusCode != expected) {
      throw LobbyException('${decoded['error'] ?? 'The server said no.'}');
    }
    return decoded;
  }
}
