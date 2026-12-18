import 'dart:convert';

import 'package:shelf/shelf.dart';
import 'package:sheephead_server/sheephead_server.dart';
import 'package:test/test.dart';

class _FakeAccounts implements ISignInDesk {
  @override
  String? emailFor(String session) => session == 's1' ? 'ann@x.co' : null;
  @override
  Future<bool> request(Object? email) async => false;
  @override
  String? verify(String code) => null;
}

class _FakeNames implements INameDesk {
  @override
  String? nameFor(String email) => email == 'bo@x.co' ? 'Bo' : null;
  @override
  bool choose(String email, Object? name) => false;
}

class _FakeTables implements IRankedTables {
  _FakeTables([this.result = _seat]);
  final RankedPlayResult result;
  String? askedFor;

  @override
  RankedPlayResult play(String email) {
    askedFor = email;
    return result;
  }

  @override
  List<RankedStandingRowDto> standings(String email, StandingsPeriod period) {
    askedFor = '$email $period';
    return const [
      RankedStandingRowDto(
        place: 1,
        email: 'bo@x.co',
        hands: 20,
        perHand: 1.5,
        isMe: false,
      ),
      RankedStandingRowDto(
        place: 2,
        email: 'ann@x.co',
        hands: 40,
        perHand: -0.25,
        isMe: true,
      ),
    ];
  }

  @override
  RankedRatingDto rating(String email) =>
      const RankedRatingDto(hands: 120, perHand: -0.5, isProvisional: false);

  @override
  RankedMatchDto match(String email) {
    askedFor = email;
    return const RankedMatchDto(
      length: 20,
      hands: [RankedHandDto(points: 3, ai: 1, vsAi: 2, hasLeft: true)],
    );
  }
}

const _seat = RankedSeat(code: 'T1', token: 'tok', seat: 1, hand: 2);

Future<(int, String)?> _send(Request request, [_FakeTables? tables]) async {
  final response = await RankedRoutes(
    _FakeAccounts(),
    tables ?? _FakeTables(),
    _FakeNames(),
  ).route(request);
  if (response == null) return null;
  return (response.statusCode, await response.readAsString());
}

Request _play(Object body) =>
    Request('POST', Uri.parse('http://x/ranked/play'), body: jsonEncode(body));

void main() {
  test('a signed-in player gets their table, seat and hand', () async {
    // Given
    final tables = _FakeTables();

    // When
    final response = await _send(_play({'session': 's1'}), tables);

    // Then
    expect(response, (200, '{"code":"T1","token":"tok","seat":1,"hand":2}'));
    expect(tables.askedFor, 'ann@x.co');
  });

  test('someone not signed in may not play', () async {
    // Then
    expect((await _send(_play({'session': 'no'})))!.$1, 403);
  });

  test('a full server is 503', () async {
    // Then
    expect(
      (await _send(
        _play({'session': 's1'}),
        _FakeTables(const RankedTablesFull()),
      ))!.$1,
      503,
    );
  });

  test('a signed-in player gets their match; anyone else is refused', () async {
    // Then
    expect(
      await _send(
        Request('GET', Uri.parse('http://x/ranked/match?session=s1')),
      ),
      (
        200,
        '{"length":20,"hands":[{"points":3,"ai":1,"vsAi":2,"hasLeft":true}],'
            '"rating":{"hands":120,"perHand":-0.5,"isProvisional":false}}',
      ),
    );
    expect(
      (await _send(
        Request('GET', Uri.parse('http://x/ranked/match?session=no')),
      ))!.$1,
      403,
    );
  });

  test('a signed-in player gets the standings, by name, for the period '
      'asked', () async {
    // Given
    final tables = _FakeTables();

    // When
    final response = await _send(
      Request(
        'GET',
        Uri.parse('http://x/ranked/standings?session=s1&period=all'),
      ),
      tables,
    );

    // Then
    expect(response, (
      200,
      '{"rows":[{"place":1,"name":"Bo","hands":20,"perHand":1.5,'
          '"isMe":false},{"place":2,"name":"A player","hands":40,'
          '"perHand":-0.25,"isMe":true}]}',
    ));
    expect(tables.askedFor, 'ann@x.co StandingsPeriod.allTime');
  });

  test('the standings are this week\'s unless all time is asked for', () async {
    // Given
    final tables = _FakeTables();

    // When
    await _send(
      Request('GET', Uri.parse('http://x/ranked/standings?session=s1')),
      tables,
    );

    // Then
    expect(tables.askedFor, 'ann@x.co StandingsPeriod.week');
  });

  test('someone not signed in cannot see the standings', () async {
    // Then
    expect(
      (await _send(
        Request('GET', Uri.parse('http://x/ranked/standings?session=no')),
      ))!.$1,
      403,
    );
  });

  test('other paths are not ranked play', () async {
    // Then
    expect(
      await _send(Request('GET', Uri.parse('http://x/ranked/play'))),
      isNull,
    );
    expect(await _send(Request('GET', Uri.parse('http://x/daily'))), isNull);
  });
}
