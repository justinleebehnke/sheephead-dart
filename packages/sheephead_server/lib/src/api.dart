import 'dart:convert';

import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf_web_socket/shelf_web_socket.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import 'create_table_parser.dart';
import 'game_table.interface.dart';
import 'player_socket.dart';
import 'table_registry.interface.dart';

/// The HTTP + WebSocket surface:
///
///     GET  /about                      → 200 {name, version, build}
///     POST /tables                     → 201 {code}
///     GET  /tables/{code}              → 200 {code, seats}
///     POST /tables/{code}/seats {name} → 201 {seat, token}
///     GET  /tables/{code}/play?token=  → WebSocket
///
/// On the WebSocket the server pushes `{type: view}` and `{type: seats}`
/// (who sits where, who is connected); the client sends
/// `{type: command, id, command}` or `{type: seatAi, id, seat}` (a computer
/// player for an empty or disconnected seat), each answered by
/// `{type: result, id, result}`.
class Api {
  Api(
    this._tables,
    this._parser,
    this._codec, {
    required bool testMode,
    String build = 'dev',
  }) : _testMode = testMode,
       _build = build;

  final ITableRegistry _tables;
  final ICreateTableParser _parser;
  final IProtocolCodec _codec;
  final bool _testMode;

  /// Which build of the server this is, e.g. a git commit.
  final String _build;

  /// Any web page may call the API: it uses no cookies, and a seat is only
  /// reachable with its secret token, so there is nothing for CORS to guard.
  static const _corsHeaders = {
    'access-control-allow-origin': '*',
    'access-control-allow-methods': 'GET, POST, OPTIONS',
    'access-control-allow-headers': 'content-type',
    'access-control-max-age': '86400',
  };

  Future<Response> handle(Request request) async {
    if (request.method == 'OPTIONS') {
      return Response(204, headers: _corsHeaders);
    }
    final response = await _route(request);
    // A WebSocket upgrade is not a CORS response; leave it untouched.
    if (response.statusCode == 101) return response;
    return response.change(headers: _corsHeaders);
  }

  Future<Response> _route(Request request) async {
    final path = request.url.pathSegments;
    final method = request.method;
    if (path case ['tables'] when method == 'POST') {
      return _openTable(request);
    }
    if (path case ['tables', final code] when method == 'GET') {
      return _withTable(code, _describe);
    }
    if (path case ['about'] when method == 'GET') {
      return _json(200, {
        'name': 'sheephead-api',
        'version': sheepheadVersion,
        'build': _build,
      });
    }
    if (path case ['tables', final code, 'seats'] when method == 'POST') {
      return _withTable(code, (table) => _join(table, request));
    }
    if (path case ['tables', final code, 'play'] when method == 'GET') {
      return _withTable(code, (table) => _play(table, request));
    }
    return _json(404, {'error': 'Not found.'});
  }

  Future<Response> _openTable(Request request) async {
    final body = await _readJson(request);
    switch (_parser.parse(body, testMode: _testMode)) {
      case InvalidTableRequest(:final message):
        return _json(400, {'error': message});
      case ForbiddenTableRequest(:final message):
        return _json(403, {'error': message});
      case ValidTableRequest(:final request):
        try {
          return switch (_tables.open(request)) {
            Opened(:final table) => _json(201, {'code': table.code}),
            TooManyTables() => _json(503, {
              'error': 'The server is full right now. Try again later.',
            }),
          };
        } on ArgumentError catch (error) {
          return _json(400, {'error': '${error.message}'});
        }
    }
  }

  Future<Response> _describe(IGameTable table) async => _json(200, {
    'code': table.code,
    'seats': [
      for (final (index, seat) in table.seats.indexed)
        {
          'seat': index,
          'kind': seat.kind.name,
          'name': seat.name,
          'isConnected': seat.isConnected,
        },
    ],
  });

  Future<Response> _join(IGameTable table, Request request) async {
    final body = await _readJson(request);
    final name = body is Map<String, Object?> ? body['name'] : null;
    if (name is! String || name.trim().isEmpty) {
      return _json(400, {'error': 'A player needs a name.'});
    }
    return switch (table.join(name.trim())) {
      Joined(:final seat, :final token) => _json(201, {
        'seat': seat,
        'token': token,
      }),
      TableFull() => _json(409, {'error': 'The table is full.'}),
    };
  }

  Future<Response> _play(IGameTable table, Request request) async {
    final token = request.url.queryParameters['token'] ?? '';
    final seat = table.seatFor(token);
    if (seat == null) return _json(401, {'error': 'Unknown seat token.'});
    final upgrade = webSocketHandler((WebSocketChannel channel, _) {
      PlayerSocket(channel, table, PlayerId(seat), _codec);
    });
    return await upgrade(request);
  }

  Future<Response> _withTable(
    String code,
    Future<Response> Function(IGameTable table) handle,
  ) async {
    final table = _tables.find(code);
    if (table == null) return _json(404, {'error': 'No table "$code".'});
    return handle(table);
  }

  Future<Object?> _readJson(Request request) async {
    final text = await request.readAsString();
    if (text.trim().isEmpty) return <String, Object?>{};
    try {
      return jsonDecode(text);
    } on FormatException {
      return null;
    }
  }

  Response _json(int status, Map<String, Object?> body) => Response(
    status,
    body: jsonEncode(body),
    headers: {'content-type': 'application/json'},
  );
}
