import 'dart:convert';

import 'package:shelf/shelf.dart';

import 'ranked_tables.interface.dart';
import 'routes.interface.dart';
import 'sign_in_desk.interface.dart';

/// Playing a ranked match over HTTP:
///
///     POST /ranked/play {session}  → 200 {code, token, seat, hand}: the
///                                  table for the player's next hand;
///                                  403 if not signed in, 503 if the
///                                  server is full
///     GET  /ranked/match?session=  → 200 {length, hands: [{points, ai,
///                                  vsAi, hasLeft}…]}: the player's
///                                  current match; 403 if not signed in
class RankedRoutes implements IRoutes {
  const RankedRoutes(this._accounts, this._tables);

  final ISignInDesk _accounts;
  final IRankedTables _tables;

  @override
  Future<Response?> route(Request request) async {
    if (request.url.pathSegments case [
      'ranked',
      'play',
    ] when request.method == 'POST') {
      final session = (await _body(request))['session'];
      final email = session is String ? _accounts.emailFor(session) : null;
      if (email == null) return _json(403, {'error': 'Sign in to play.'});
      return switch (_tables.play(email)) {
        RankedSeat(:final code, :final token, :final seat, :final hand) =>
          _json(200, {
            'code': code,
            'token': token,
            'seat': seat,
            'hand': hand,
          }),
        RankedTablesFull() => _json(503, {'error': 'The server is full.'}),
      };
    }
    if (request.url.pathSegments case [
      'ranked',
      'match',
    ] when request.method == 'GET') {
      final email = _accounts.emailFor(
        request.url.queryParameters['session'] ?? '',
      );
      if (email == null) {
        return _json(403, {'error': 'Sign in to see your match.'});
      }
      final match = _tables.match(email);
      return _json(200, {
        'length': match.length,
        'hands': [
          for (final hand in match.hands)
            {
              'points': hand.points,
              'ai': hand.ai,
              'vsAi': hand.vsAi,
              'hasLeft': hand.hasLeft,
            },
        ],
      });
    }
    return null;
  }

  Future<Map<String, Object?>> _body(Request request) async {
    try {
      final json = jsonDecode(await request.readAsString());
      return json is Map<String, Object?> ? json : const {};
    } on FormatException {
      return const {};
    }
  }

  Response _json(int status, Map<String, Object?> body) => Response(
    status,
    body: jsonEncode(body),
    headers: {'content-type': 'application/json'},
  );
}
