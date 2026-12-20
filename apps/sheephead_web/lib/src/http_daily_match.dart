import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';

import 'daily_match.dto.dart';
import 'daily_match.interface.dart';

/// The daily match through the server's `/daily`, `/daily/play` and
/// `/daily/results`.
class HttpDailyMatch implements IDailyMatch {
  const HttpDailyMatch(this._server, [this._codec = const ProtocolCodec()]);

  final Uri _server;
  final IProtocolCodec _codec;
  static const _wait = Duration(seconds: 20);

  @override
  Future<DailyMatchDto?> today() async => switch (await _get('/daily', {})) {
    {'date': final String date, 'hands': final int hands} => DailyMatchDto(
      date: date,
      hands: hands,
    ),
    _ => null,
  };

  @override
  Future<DailyTicketDto?> play(String session) async {
    try {
      final response = await http
          .post(
            _server.resolve('/daily/play'),
            headers: {'content-type': 'application/json'},
            body: jsonEncode({'session': session}),
          )
          .timeout(_wait);
      if (response.statusCode != 200) return null;
      return switch (jsonDecode(response.body)) {
        {
          'code': final String code,
          'token': final String token,
          'seat': final int seat,
          'hand': final int hand,
        } =>
          DailyTicketDto(code: code, token: token, seat: seat, hand: hand),
        _ => null,
      };
    } on Object {
      return null;
    }
  }

  @override
  Future<DailyResultsDto?> results(String session) async {
    final json = await _get('/daily/results', {'session': session});
    if (json case {'hands': final List<Object?> hands}) {
      final rank = (json as Map)['rank'];
      return DailyResultsDto(
        hands: [
          for (final hand in hands)
            if (hand case {
              'points': final int points,
              'best': final int best,
              'ai': final int ai,
              'novice': final num novice,
              'seed': final int seed,
              'seat': final int seat,
            })
              DailyHandResultDto(
                points: points,
                best: best,
                ai: ai,
                novice: novice.toDouble(),
                seed: seed,
                seat: seat,
                moments: _moments((hand as Map)['moments']),
              ),
        ],
        place: rank is Map ? rank['place'] as int? : null,
        of: rank is Map ? rank['of'] as int? : null,
        streak: json['streak'] as int? ?? 0,
      );
    }
    return null;
  }

  /// Each moment the server tells, its moves read back into commands
  /// (whose seat does not matter here).
  List<DailyMomentDto> _moments(Object? json) => [
    if (json is List)
      for (final moment in json)
        if (moment case {
          'played': final Object played,
          'ai': final Object ai,
          'points': final int points,
          'inHindsight': final int inHindsight,
          'summary': final String summary,
          'reasons': final List<Object?> reasons,
        })
          if ((
                _codec.decodeCommand(played, const PlayerId(0)),
                _codec.decodeCommand(ai, const PlayerId(0)),
              )
              case (final CommandDto played, final CommandDto aiChoice))
            DailyMomentDto(
              played: played,
              aiChoice: aiChoice,
              points: points,
              inHindsight: inHindsight,
              summary: summary,
              reasons: [for (final r in reasons) '$r'],
              trick: switch (moment['trick']) {
                final int trick => trick,
                _ => 0,
              },
              table: switch (moment['table']) {
                final List<Object?> cards => [
                  for (final c in cards) ?_codec.decodeCard(c),
                ],
                _ => const [],
              },
            ),
  ];

  @override
  Future<List<StandingRowDto>?> standings(
    String session, {
    required bool allTime,
  }) async {
    final json = await _get('/daily/standings', {
      'session': session,
      'period': allTime ? 'all' : 'week',
    });
    if (json case {'rows': final List<Object?> rows}) {
      return [
        for (final row in rows)
          if (row case {
            'place': final int place,
            'name': final String name,
            'days': final int days,
            'avgVsAi': final num avg,
            'isMe': final bool isMe,
          })
            StandingRowDto(
              place: place,
              name: name,
              days: days,
              avgVsAi: avg.toDouble(),
              isMe: isMe,
            ),
      ];
    }
    return null;
  }

  @override
  Future<DailyHistoryDto?> history(String session) async {
    final json = await _get('/daily/history', {'session': session});
    if (json case {
      'days': final List<Object?> days,
      'daysPlayed': final int daysPlayed,
      'avgVsAi': final num avgVsAi,
      'streak': final int streak,
      'bestStreak': final int bestStreak,
    }) {
      return DailyHistoryDto(
        days: [
          for (final day in days)
            if (day case {
              'date': final String date,
              'points': final int points,
              'ai': final int ai,
              'vsAi': final int vsAi,
            })
              DailyHistoryDayDto(
                date: date,
                points: points,
                ai: ai,
                vsAi: vsAi,
              ),
        ],
        daysPlayed: daysPlayed,
        avgVsAi: avgVsAi.toDouble(),
        streak: streak,
        bestStreak: bestStreak,
      );
    }
    return null;
  }

  /// The JSON a 200 answer carries, or null.
  @override
  Future<List<LeaderboardRowDto>?> leaderboard(String session) async {
    final json = await _get('/daily/leaderboard', {'session': session});
    if (json case {'rows': final List<Object?> rows}) {
      return [
        for (final row in rows)
          if (row case {
            'place': final int place,
            'name': final String name,
            'total': final int total,
            'hands': final List<Object?> hands,
            'isMe': final bool isMe,
          })
            LeaderboardRowDto(
              place: place,
              name: name,
              total: total,
              hands: hands.whereType<int>().toList(),
              isMe: isMe,
            ),
      ];
    }
    return null;
  }

  Future<Object?> _get(String path, Map<String, String> query) async {
    try {
      final url = _server.replace(
        path: path,
        queryParameters: query.isEmpty ? null : query,
      );
      final response = await http.get(url).timeout(_wait);
      return response.statusCode == 200 ? jsonDecode(response.body) : null;
    } on Object {
      return null;
    }
  }
}
