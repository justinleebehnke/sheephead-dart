import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import 'game_client.interface.dart';
import 'game_socket.interface.dart';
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
    GameEndRule gameEnd = GameEndRule.endOnSchedule,
    AllPassRule allPass = AllPassRule.doubles,
    bool isLeasterTricklessWinAllowed = false,
    bool isRoundOfDoublesCutEnabled = true,
    bool isTiedHandRoundOfDoubles = true,
  }) async {
    final body = await _post('/tables', {
      'rounds': rounds,
      'gameEnd': gameEnd.name,
      'allPass': allPass.name,
      'leasterTricklessWin': isLeasterTricklessWinAllowed,
      'cutDoubles': isRoundOfDoublesCutEnabled,
      'tiedHandDoubles': isTiedHandRoundOfDoubles,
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
    final connector = _WebSocketConnector(_playUri(code, token));
    final IGameSocket socket;
    try {
      socket = await connector.connect();
    } on Object {
      throw const LobbyException('The server refused the connection.');
    }
    final greeting = Completer<Object?>();
    // The server greets every connection with the table as it stands.
    final messages = socket.messages.asBroadcastStream();
    final greeted = messages.listen((m) {
      final json = jsonDecode(m as String);
      if (!greeting.isCompleted && json is Map && json['type'] == 'view') {
        greeting.complete(json['view']);
      }
    });
    final firstView = _codec.decodeView(await greeting.future)!;
    // Attach the client before letting go of the greeting listener, so no
    // message arrives with nobody listening.
    final client = RemoteGameClient(
      _ReplayedSocket(messages, socket),
      connector,
      _codec,
      firstView: firstView,
    );
    await greeted.cancel();
    return client;
  }

  // Spell the port out: changing only the scheme would lose the default
  // HTTPS port and connect to port 0.
  Uri _playUri(String code, String token) => Uri(
    scheme: _server.scheme == 'https' ? 'wss' : 'ws',
    host: _server.host,
    port: _server.port,
    path: '/tables/$code/play',
    queryParameters: {'token': token},
  );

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

class _WebSocketConnector implements ISocketConnector {
  const _WebSocketConnector(this._uri);

  final Uri _uri;

  @override
  Future<IGameSocket> connect() async {
    final channel = WebSocketChannel.connect(_uri);
    await channel.ready;
    return _ChannelSocket(channel);
  }
}

class _ChannelSocket implements IGameSocket {
  const _ChannelSocket(this._channel);

  final WebSocketChannel _channel;

  @override
  Stream<Object?> get messages => _channel.stream;

  @override
  void send(String message) => _channel.sink.add(message);
}

/// The first connection's stream, already listened to for the greeting.
class _ReplayedSocket implements IGameSocket {
  const _ReplayedSocket(this.messages, this._socket);

  @override
  final Stream<Object?> messages;
  final IGameSocket _socket;

  @override
  void send(String message) => _socket.send(message);
}
