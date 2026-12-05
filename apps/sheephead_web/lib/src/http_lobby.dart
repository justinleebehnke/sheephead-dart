import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:sheephead_engine/sheephead_engine.dart' hide Card;
import 'package:sheephead_protocol/sheephead_protocol.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import 'game_client.interface.dart';
import 'game_socket.interface.dart';
import 'lobby.interface.dart';
import 'remote_game_client.dart';
import 'seat_store.interface.dart';
import 'table_invite.dto.dart';

class HttpLobby implements ILobby {
  const HttpLobby(this._server, this._codec, this._seats);

  final Uri _server;
  final IProtocolCodec _codec;
  final ISeatStore _seats;

  @override
  Future<String> openTable({
    required int rounds,
    required int aiSeats,
    GameEndRule gameEnd = GameEndRule.endOnSchedule,
    AllPassRule allPass = AllPassRule.doubles,
    bool isLeasterTricklessWinAllowed = false,
    bool isRoundOfDoublesCutEnabled = true,
    bool isTiedHandRoundOfDoubles = true,
    bool isPartnerOddsShown = false,
    bool isLastTrickAutoPlayed = true,
    bool isAutoLayDown = true,
    bool isObservingAllowed = false,
    bool isFaceUp = false,
    int turnSeconds = 0,
    int seatCount = 4,
    AiKind opponents = AiKind.rules,
    bool isCountingAidAllowed = true,
  }) async {
    final body = await _post('/tables', {
      'rounds': rounds,
      'gameEnd': gameEnd.name,
      'allPass': allPass.name,
      'leasterTricklessWin': isLeasterTricklessWinAllowed,
      'cutDoubles': isRoundOfDoublesCutEnabled,
      'tiedHandDoubles': isTiedHandRoundOfDoubles,
      'partnerOdds': isPartnerOddsShown,
      'autoLastTrick': isLastTrickAutoPlayed,
      'autoLayDown': isAutoLayDown,
      'allowObservers': isObservingAllowed,
      'faceUp': isFaceUp,
      'turnSeconds': turnSeconds,
      'seats': seatCount,
      'countingAids': isCountingAidAllowed,
      'aiSeats': {
        for (var i = 0; i < aiSeats; i++)
          '${seatCount - 1 - i}': opponents.name,
      },
    }, expected: 201);
    return body['code']! as String;
  }

  @override
  Future<TableInviteDto> invite(String code) async {
    code = code.trim().toUpperCase();
    final http.Response response;
    try {
      response = await http.get(_server.resolve('/tables/$code'));
    } on Object {
      throw const LobbyException('Could not reach the server.');
    }
    if (response.statusCode != 200) {
      throw const LobbyException('That table has ended or never existed.');
    }
    final seats = ((jsonDecode(response.body) as Map)['seats'] as List)
        .cast<Map<String, Object?>>();
    return TableInviteDto(
      code: code,
      host: [
        for (final s in seats)
          if (s['kind'] == 'human') s['name'] as String,
      ].firstOrNull,
      openSeats: seats.where((s) => s['kind'] == 'open').length,
    );
  }

  @override
  Future<IGameClient> watch(String code, String name) async {
    code = code.trim().toUpperCase();
    final body = await _post('/tables/$code/observers', {
      'name': name.trim().isEmpty ? 'Someone' : name.trim(),
    }, expected: 201);
    return _connect(code, body['token']! as String);
  }

  @override
  Future<IGameClient> sitDown(String code, String name) async {
    code = code.trim().toUpperCase();
    final remembered = _seats.tokenFor(code);
    if (remembered != null) {
      try {
        return await _connect(code, remembered);
      } on Object {
        // The seat is gone; take a new one.
      }
    }
    final body = await _post('/tables/$code/seats', {
      'name': name,
    }, expected: 201);
    final token = body['token']! as String;
    _seats.remember(code, token);
    return _connect(code, token);
  }

  Future<IGameClient> _connect(String code, String token) async {
    final connector = _Connector(
      Uri(
        scheme: _server.scheme == 'https' ? 'wss' : 'ws',
        host: _server.host,
        port: _server.port,
        path: '/tables/$code/play',
        queryParameters: {'token': token},
      ),
    );
    final socket = await connector.connect();
    final messages = socket.messages.asBroadcastStream();
    final greeting = Completer<Object?>();
    final greeted = messages.listen((m) {
      final json = jsonDecode(m as String);
      if (!greeting.isCompleted && json is Map && json['type'] == 'view') {
        greeting.complete(json['view']);
      }
    });
    final firstView = _codec.decodeView(
      await greeting.future.timeout(const Duration(seconds: 10)),
    )!;
    final client = RemoteGameClient(
      _Replayed(messages, socket),
      connector,
      _codec,
      firstView: firstView,
    );
    await greeted.cancel();
    return client;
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
      throw const LobbyException('Could not reach the server.');
    }
    final decoded = jsonDecode(response.body) as Map<String, Object?>;
    if (response.statusCode != expected) {
      throw LobbyException('${decoded['error'] ?? 'The server said no.'}');
    }
    return decoded;
  }
}

class _Connector implements ISocketConnector {
  const _Connector(this._uri);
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

  @override
  void close() => _channel.sink.close();
}

class _Replayed implements IGameSocket {
  const _Replayed(this.messages, this._socket);

  @override
  final Stream<Object?> messages;
  final IGameSocket _socket;

  @override
  void send(String message) => _socket.send(message);

  @override
  void close() => _socket.close();
}
