import 'dart:convert';

import 'package:shelf/shelf.dart';

import 'human_ranked_tables.interface.dart';
import 'name_desk.interface.dart';
import 'routes.interface.dart';
import 'sign_in_desk.interface.dart';

/// Human ranked matches over HTTP (Epic K.7):
///
///     POST /human-ranked/open {session, seats?} → 200 {code, token, seat}:
///                                  a new match of 4 (or 5) seats, the
///                                  player seated; 400 for another size,
///                                  403 if not signed in, 503 if the
///                                  server is full
///     POST /human-ranked/join {session, code}  → 200 {code, token, seat};
///                                  403 if not signed in, 404 for no such
///                                  match, 409 when every seat is taken
///     GET  /human-ranked/current?session= → 200 {code}: the player's
///                                  unfinished match, code null for none;
///                                  403 if not signed in
///     GET  /human-ranked/standings?session= → 200 {rows: [{place, name,
///                                  rating, matches, isProvisional,
///                                  isMe}…]}; 403 if not signed in
class HumanRankedRoutes implements IRoutes {
  const HumanRankedRoutes(this._accounts, this._tables, this._names);

  final ISignInDesk _accounts;
  final IHumanRankedTables _tables;
  final INameDesk _names;

  @override
  Future<Response?> route(Request request) async {
    if (request.url.pathSegments case [
      'human-ranked',
      'current',
    ] when request.method == 'GET') {
      final email = _accounts.emailFor(
        request.url.queryParameters['session'] ?? '',
      );
      if (email == null) return _json(403, {'error': 'Sign in to play.'});
      return _json(200, {'code': _tables.current(email)});
    }
    if (request.url.pathSegments case [
      'human-ranked',
      'standings',
    ] when request.method == 'GET') {
      final email = _accounts.emailFor(
        request.url.queryParameters['session'] ?? '',
      );
      if (email == null) {
        return _json(403, {'error': 'Sign in to see the standings.'});
      }
      return _json(200, {
        'rows': [
          for (final row in _tables.standings(email))
            {
              'place': row.place,
              'name': _names.nameFor(row.email) ?? _unnamed,
              'rating': row.rating,
              'matches': row.matches,
              'isProvisional': row.isProvisional,
              'isMe': row.isMe,
            },
        ],
      });
    }
    if (request.method != 'POST') return null;
    final action = switch (request.url.pathSegments) {
      ['human-ranked', final action] => action,
      _ => null,
    };
    if (action != 'open' && action != 'join') return null;
    final body = await _body(request);
    final session = body['session'];
    final email = session is String ? _accounts.emailFor(session) : null;
    if (email == null) return _json(403, {'error': 'Sign in to play.'});
    final name = _names.nameFor(email) ?? _unnamed;
    if (action == 'join') {
      final code = body['code'];
      if (code is! String) return _json(404, {'error': 'No such match.'});
      return _reply(_tables.join(email, name, code));
    }
    final seats = body['seats'] ?? 4;
    if (seats != 4 && seats != 5) {
      return _json(400, {'error': 'A match is 4 or 5 seats.'});
    }
    return _reply(_tables.open(email, name, seats: seats as int));
  }

  Response _reply(HumanRankedResult result) => switch (result) {
    HumanRankedSeat(:final code, :final token, :final seat) => _json(200, {
      'code': code,
      'token': token,
      'seat': seat,
    }),
    NoSuchHumanRanked() => _json(404, {'error': 'No such match.'}),
    HumanRankedFull() => _json(409, {'error': 'Every seat is taken.'}),
    HumanRankedTablesFull() => _json(503, {'error': 'The server is full.'}),
  };

  /// Shown for a player who has chosen no name.
  static const _unnamed = 'A player';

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
