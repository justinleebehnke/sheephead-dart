import 'dart:convert';

import 'package:sheephead_server/sheephead_server.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

class _FakeAccounts implements ISignInDesk {
  @override
  String? emailFor(String session) => session == 's1' ? 'ann@x.co' : null;
  @override
  Future<bool> request(Object? email) async => false;
  @override
  String? verify(String code) => null;
}

class _FakeTables implements IDailyTables {
  _FakeTables(this.result);
  final DailyPlayResult result;
  String? askedFor;
  var isRanked = true;
  String? historyFor;
  StandingsPeriod? standingsFor;
  @override
  List<StandingRowDto> standings(String email, StandingsPeriod period) {
    standingsFor = period;
    return const [
      StandingRowDto(
        place: 1,
        email: 'bo@example.com',
        days: 3,
        avgVsAi: 2.5,
        isMe: false,
      ),
      StandingRowDto(
        place: 2,
        email: 'ann@example.com',
        days: 4,
        avgVsAi: -1,
        isMe: true,
      ),
    ];
  }

  @override
  DailyHistoryDto history(String email) {
    historyFor = email;
    return const DailyHistoryDto(
      days: [DailyHistoryDayDto(date: '2026-12-05', points: 7, ai: 4, vsAi: 3)],
      daysPlayed: 1,
      avgVsAi: 3,
      streak: 1,
      bestStreak: 2,
    );
  }

  @override
  DailyResultsDto results(String email) => DailyResultsDto(
    hands: const [
      DailyHandResultDto(
        points: 2,
        best: 9,
        ai: 1,
        novice: -1.5,
        seed: 104,
        seat: 1,
      ),
    ],
    place: isRanked ? 3 : null,
    of: isRanked ? 7 : null,
  );
  List<LeaderboardRowDto>? board = const [
    LeaderboardRowDto(
      place: 1,
      email: 'bo@example.com',
      total: 9,
      hands: [3, 2, 2, 2],
      isMe: false,
    ),
    LeaderboardRowDto(
      place: 2,
      email: 'ann@example.com',
      total: 4,
      hands: [1, 1, 1, 1],
      isMe: true,
    ),
  ];
  @override
  List<LeaderboardRowDto>? leaderboard(String email) => board;
  @override
  DailyPlayResult play(String email) {
    askedFor = email;
    return result;
  }
}

const _seat = DailySeat(code: 'T1', token: 'tok', seat: 2, hand: 1);

class _FakeNames implements INameDesk {
  @override
  String? nameFor(String email) => email == 'bo@example.com' ? 'Bo' : null;
  @override
  bool choose(String email, Object? name) => false;
}

Future<(int, String)?> _send(
  DailyPlayResult result,
  Request request, [
  _FakeTables? tables,
]) async {
  final response = await DailyPlayRoutes(
    _FakeAccounts(),
    tables ?? _FakeTables(result),
    _FakeNames(),
  ).route(request);
  if (response == null) return null;
  return (response.statusCode, await response.readAsString());
}

Request _play(Object body) =>
    Request('POST', Uri.parse('http://x/daily/play'), body: jsonEncode(body));

void main() {
  test('a signed-in player gets their table, seat and hand', () async {
    // Given
    final tables = _FakeTables(_seat);

    // When
    final answer = await _send(_seat, _play({'session': 's1'}), tables);

    // Then
    expect(tables.askedFor, 'ann@x.co');
    expect(answer, (200, '{"code":"T1","token":"tok","seat":2,"hand":1}'));
  });

  test('someone not signed in is refused', () async {
    // Then
    expect((await _send(_seat, _play({'session': 'nope'})))!.$1, 403);
    expect((await _send(_seat, _play({})))!.$1, 403);
  });

  test('no match today is 404; a full server is 503', () async {
    // Then
    expect(
      (await _send(const NoMatchToday(), _play({'session': 's1'})))!.$1,
      404,
    );
    expect(
      (await _send(const TablesFull(), _play({'session': 's1'})))!.$1,
      503,
    );
  });

  test('a player not yet ranked gets no rank', () async {
    // Given
    final tables = _FakeTables(_seat)..isRanked = false;

    // When
    final answer = await _send(
      _seat,
      Request('GET', Uri.parse('http://x/daily/results?session=s1')),
      tables,
    );

    // Then
    expect(answer!.$2, isNot(contains('rank')));
  });

  test('a day already played is 409', () async {
    // Then
    expect((await _send(const DayDone(), _play({'session': 's1'})))!.$1, 409);
  });

  test(
    'a signed-in player gets their scores; anyone else is refused',
    () async {
      // Then
      expect(
        await _send(
          _seat,
          Request('GET', Uri.parse('http://x/daily/results?session=s1')),
        ),
        (
          200,
          '{"hands":[{"points":2,"best":9,"ai":1,"novice":-1.5,"moments":[],'
              '"seed":104,"seat":1}],'
              '"rank":{"place":3,"of":7},"streak":0}',
        ),
      );
      expect(
        (await _send(
          _seat,
          Request('GET', Uri.parse('http://x/daily/results?session=no')),
        ))!.$1,
        403,
      );
    },
  );

  test('other paths and methods are not daily play', () async {
    // Then
    expect(
      await _send(_seat, Request('GET', Uri.parse('http://x/daily/play'))),
      isNull,
    );
    expect(
      await _send(_seat, Request('POST', Uri.parse('http://x/daily'))),
      isNull,
    );
  });

  test('answers are JSON', () async {
    // When
    final response = await DailyPlayRoutes(
      _FakeAccounts(),
      _FakeTables(_seat),
      _FakeNames(),
    ).route(_play({'session': 's1'}));

    // Then
    expect(response!.headers['content-type'], 'application/json');
  });

  test('the leaderboard shows names, never emails; a player with no name '
      'is "A player"', () async {
    // Then
    expect(
      await _send(
        _seat,
        Request('GET', Uri.parse('http://x/daily/leaderboard?session=s1')),
      ),
      (
        200,
        '{"rows":[{"place":1,"name":"Bo","total":9,"hands":[3,2,2,2],'
            '"isMe":false},{"place":2,"name":"A player","total":4,'
            '"hands":[1,1,1,1],"isMe":true}]}',
      ),
    );
  });

  test('the leaderboard is 409 until the day is finished, 403 if not '
      'signed in', () async {
    // Given
    final tables = _FakeTables(_seat)..board = null;

    // Then
    Request get(String session) => Request(
      'GET',
      Uri.parse('http://x/daily/leaderboard?session=$session'),
    );
    expect((await _send(_seat, get('s1'), tables))!.$1, 409);
    expect((await _send(_seat, get('nope')))!.$1, 403);
  });

  test('a signed-in player gets their history, as JSON', () async {
    // Given
    final tables = _FakeTables(_seat);

    // When
    final response = await _send(
      _seat,
      Request('GET', Uri.parse('http://x/daily/history?session=s1')),
      tables,
    );

    // Then
    expect(response, (
      200,
      '{"days":[{"date":"2026-12-05","points":7,"ai":4,"vsAi":3}],'
          '"daysPlayed":1,"avgVsAi":3.0,"streak":1,"bestStreak":2}',
    ));
    expect(tables.historyFor, isNotNull);
  });

  test('someone not signed in gets no history', () async {
    // When
    final response = await _send(
      _seat,
      Request('GET', Uri.parse('http://x/daily/history?session=no')),
    );

    // Then
    expect(response!.$1, 403);
  });

  test('the standings show names, never emails, for the period asked', () async {
    // Given
    final tables = _FakeTables(_seat);

    // When
    final response = await _send(
      _seat,
      Request(
        'GET',
        Uri.parse('http://x/daily/standings?session=s1&period=all'),
      ),
      tables,
    );

    // Then
    expect(response, (
      200,
      '{"rows":[{"place":1,"name":"Bo","days":3,"avgVsAi":2.5,"isMe":false},'
          '{"place":2,"name":"A player","days":4,"avgVsAi":-1.0,"isMe":true}]}',
    ));
    expect(tables.standingsFor, StandingsPeriod.allTime);
  });

  test('the standings are this week\'s unless all time is asked', () async {
    // Given
    final tables = _FakeTables(_seat);

    // When
    await _send(
      _seat,
      Request('GET', Uri.parse('http://x/daily/standings?session=s1')),
      tables,
    );

    // Then
    expect(tables.standingsFor, StandingsPeriod.week);
  });

  test('someone not signed in gets no standings', () async {
    // When
    final response = await _send(
      _seat,
      Request('GET', Uri.parse('http://x/daily/standings?session=no')),
    );

    // Then
    expect(response!.$1, 403);
  });
}
