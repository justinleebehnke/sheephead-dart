import 'dart:convert';

import 'package:shelf/shelf.dart';

import 'daily_results.dto.dart';
import 'daily_tables.interface.dart';
import 'name_desk.interface.dart';
import 'routes.interface.dart';
import 'sign_in_desk.interface.dart';

/// Playing today's match over HTTP:
///
///     POST /daily/play {session} → 200 {code, token, seat, hand}: the
///                                  table for the player's next hand;
///                                  403 if not signed in, 404 if there is
///                                  no match today, 409 once every hand is
///                                  played, 503 if the server is full
///     GET  /daily/results?session= → 200 {hands: [{points, best, ai,
///                                  novice}…], rank?: {place, of}}: each
///                                  hand finished today, and once the day
///                                  is, its place; streak: days in a row
///                                  finished; 403 if not signed in
///     GET  /daily/history?session= → 200 {days: [{date, points, ai,
///                                  vsAi}…], daysPlayed, avgVsAi, streak,
///                                  bestStreak}: every day the player
///                                  finished, newest first; 403 if not
///                                  signed in
///     GET  /daily/standings?session=&period=week|all → 200 {rows:
///                                  [{place, name, days, avgVsAi, isMe}…]}:
///                                  by average points against the AI, this
///                                  week (the default) or all time; 403 if
///                                  not signed in
///     GET  /daily/leaderboard?session= → 200 {rows: [{place, name, total,
///                                  hands, isMe}…]}: by chosen name, never
///                                  email; 409 until the player finishes
///                                  the day; 403 if not signed in
class DailyPlayRoutes implements IRoutes {
  const DailyPlayRoutes(this._accounts, this._tables, this._names);

  final ISignInDesk _accounts;
  final IDailyTables _tables;
  final INameDesk _names;

  /// Shown for a player who has chosen no name.
  static const _unnamed = 'A player';

  @override
  Future<Response?> route(Request request) async {
    if (request.url.pathSegments case [
      'daily',
      'results',
    ] when request.method == 'GET') {
      final email = _accounts.emailFor(
        request.url.queryParameters['session'] ?? '',
      );
      return email == null
          ? _json(403, {'error': 'Sign in to see your scores.'})
          : _json(200, _encode(_tables.results(email)));
    }
    if (request.url.pathSegments case [
      'daily',
      'history',
    ] when request.method == 'GET') {
      final email = _accounts.emailFor(
        request.url.queryParameters['session'] ?? '',
      );
      if (email == null) {
        return _json(403, {'error': 'Sign in to see your history.'});
      }
      final history = _tables.history(email);
      return _json(200, {
        'days': [
          for (final day in history.days)
            {
              'date': day.date,
              'points': day.points,
              'ai': day.ai,
              'vsAi': day.vsAi,
            },
        ],
        'daysPlayed': history.daysPlayed,
        'avgVsAi': history.avgVsAi,
        'streak': history.streak,
        'bestStreak': history.bestStreak,
      });
    }
    if (request.url.pathSegments case [
      'daily',
      'standings',
    ] when request.method == 'GET') {
      final query = request.url.queryParameters;
      final email = _accounts.emailFor(query['session'] ?? '');
      if (email == null) {
        return _json(403, {'error': 'Sign in to see the standings.'});
      }
      final period = query['period'] == 'all'
          ? StandingsPeriod.allTime
          : StandingsPeriod.week;
      return _json(200, {
        'rows': [
          for (final row in _tables.standings(email, period))
            {
              'place': row.place,
              'name': _names.nameFor(row.email) ?? _unnamed,
              'days': row.days,
              'avgVsAi': row.avgVsAi,
              'isMe': row.isMe,
            },
        ],
      });
    }
    if (request.url.pathSegments case [
      'daily',
      'leaderboard',
    ] when request.method == 'GET') {
      final email = _accounts.emailFor(
        request.url.queryParameters['session'] ?? '',
      );
      if (email == null) {
        return _json(403, {'error': 'Sign in to see the leaderboard.'});
      }
      final rows = _tables.leaderboard(email);
      if (rows == null) {
        return _json(409, {'error': 'Finish today\'s match to see it.'});
      }
      return _json(200, {
        'rows': [
          for (final row in rows)
            {
              'place': row.place,
              'name': _names.nameFor(row.email) ?? _unnamed,
              'total': row.total,
              'hands': row.hands,
              'isMe': row.isMe,
            },
        ],
      });
    }
    if (request.url.pathSegments case [
      'daily',
      'play',
    ] when request.method == 'POST') {
      final session = (await _body(request))['session'];
      final email = session is String ? _accounts.emailFor(session) : null;
      if (email == null) return _json(403, {'error': 'Sign in to play.'});
      return switch (_tables.play(email)) {
        DailySeat(:final code, :final token, :final seat, :final hand) => _json(
          200,
          {'code': code, 'token': token, 'seat': seat, 'hand': hand},
        ),
        NoMatchToday() => _json(404, {'error': 'No match today.'}),
        DayDone() => _json(409, {'error': 'Today\'s match is played.'}),
        TablesFull() => _json(503, {'error': 'The server is full.'}),
      };
    }
    return null;
  }

  Map<String, Object?> _encode(DailyResultsDto results) => {
    'hands': [
      for (final hand in results.hands)
        {
          'points': hand.points,
          'best': hand.best,
          'ai': hand.ai,
          'novice': hand.novice,
          'moments': hand.moments,
          'seed': hand.seed,
          'seat': hand.seat,
        },
    ],
    if (results case DailyResultsDto(:final int place, :final int of))
      'rank': {'place': place, 'of': of},
    'streak': results.streak,
  };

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
