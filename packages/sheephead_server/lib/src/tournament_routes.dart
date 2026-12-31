import 'dart:convert';

import 'package:shelf/shelf.dart';

import 'name_desk.interface.dart';
import 'routes.interface.dart';
import 'sign_in_desk.interface.dart';
import 'tournament_desk.interface.dart';
import 'tournament_tables.interface.dart';

/// Tournaments over HTTP:
///
///     POST /tournaments?token= {id, name, startsAt, endsAt} → 200 if the
///                                  maintainer's, else 403
///     GET  /tournament?session=    → 200 {name, endsAt, isOpen, length,
///                                  played, points}; 404 if none
///     POST /tournament/play {session} → 200 {code, token, seat, hand};
///                                  404 if none, 409 if closed or
///                                  finished, 503 if the server is full
///     GET  /tournament/standings?session= → 200 {rows: [{place, name,
///                                  played, points, isMe}…]}
///
/// Each but the first is 403 for someone not signed in.
class TournamentRoutes implements IRoutes {
  const TournamentRoutes(this._accounts, this._desk, this._tables, this._names);

  final ISignInDesk _accounts;
  final ITournamentDesk _desk;
  final ITournamentTables _tables;
  final INameDesk _names;

  /// Shown for a player who has chosen no name.
  static const _unnamed = 'A player';

  @override
  Future<Response?> route(Request request) async {
    final query = request.url.queryParameters;
    switch ((request.method, request.url.pathSegments)) {
      case ('POST', ['tournaments']):
        return _desk.create(query['token'] ?? '', await _body(request))
            ? _json(200, {'taken': true})
            : _json(403, {'error': 'Not taken.'});
      case ('GET', ['tournament']):
        final email = _accounts.emailFor(query['session'] ?? '');
        if (email == null) return _signIn();
        final p = _tables.progress(email);
        if (p == null) return _json(404, {'error': 'No tournament.'});
        return _json(200, {
          'name': p.name,
          'endsAt': p.endsAt,
          'isOpen': p.isOpen,
          'length': p.length,
          'played': p.played,
          'points': p.points,
        });
      case ('POST', ['tournament', 'play']):
        final session = (await _body(request))['session'];
        final email = session is String ? _accounts.emailFor(session) : null;
        if (email == null) return _signIn();
        return switch (_tables.play(email)) {
          TournamentSeat(:final code, :final token, :final seat, :final hand) =>
            _json(200, {
              'code': code,
              'token': token,
              'seat': seat,
              'hand': hand,
            }),
          NoTournament() => _json(404, {'error': 'No tournament.'}),
          TournamentClosed() => _json(409, {'error': 'It is over.'}),
          TournamentFinished() => _json(409, {
            'error': 'You have played every hand.',
          }),
          TournamentTablesFull() => _json(503, {
            'error': 'The server is full.',
          }),
        };
      case ('GET', ['tournament', 'standings']):
        final email = _accounts.emailFor(query['session'] ?? '');
        if (email == null) return _signIn();
        return _json(200, {
          'rows': [
            for (final row in _tables.standings(email))
              {
                'place': row.place,
                'name': row.aiName ?? _names.nameFor(row.email) ?? _unnamed,
                'played': row.played,
                'points': row.points,
                'isMe': row.isMe,
              },
          ],
        });
    }
    return null;
  }

  Response _signIn() => _json(403, {'error': 'Sign in first.'});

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
