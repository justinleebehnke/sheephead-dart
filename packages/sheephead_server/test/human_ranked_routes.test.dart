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
  String? nameFor(String email) => email == 'ann@x.co' ? 'Ann' : null;
  @override
  bool choose(String email, Object? name) => false;
}

/// Answers every request with [result], noting what it was asked.
class _FakeTables implements IHumanRankedTables {
  _FakeTables([this.result = _seat]);
  final HumanRankedResult result;
  String? asked;

  @override
  HumanRankedResult open(String email, String name, {required int seats}) {
    asked = 'open $email $name $seats';
    return result;
  }

  @override
  List<HumanStandingRowDto> standings(String email) => [
    HumanStandingRowDto(
      place: 1,
      email: 'ann@x.co',
      rating: 1516.25,
      matches: 1,
      isProvisional: true,
      isMe: email == 'ann@x.co',
    ),
    const HumanStandingRowDto(
      place: 2,
      email: 'zed@x.co',
      rating: 1484,
      matches: 6,
      isProvisional: false,
      isMe: false,
    ),
  ];

  @override
  String? current(String email) => email == 'ann@x.co' ? 'ABCD' : null;

  @override
  HumanRankedResult join(String email, String name, String code) {
    asked = 'join $email $name $code';
    return result;
  }
}

const _seat = HumanRankedSeat(code: 'ABCD', token: 'tok', seat: 2);

Future<Response?> _post(
  String path,
  Map<String, Object?> body, [
  _FakeTables? tables,
]) => HumanRankedRoutes(
  _FakeAccounts(),
  tables ?? _FakeTables(),
  _FakeNames(),
).route(Request('POST', Uri.parse('http://x$path'), body: jsonEncode(body)));

Future<(int, Object?)> _read(Future<Response?> response) async {
  final r = (await response)!;
  return (r.statusCode, jsonDecode(await r.readAsString()));
}

void main() {
  test('opening a match seats the signed-in player under their name', () async {
    // Given
    final tables = _FakeTables();

    // When
    final reply = await _read(
      _post('/human-ranked/open', {'session': 's1', 'seats': 5}, tables),
    );

    // Then
    expect(reply.$1, 200);
    expect(reply.$2, {'code': 'ABCD', 'token': 'tok', 'seat': 2});
    expect(tables.asked, 'open ann@x.co Ann 5');
  });

  test('a match is four-handed unless five is asked for', () async {
    // Given
    final tables = _FakeTables();

    // When
    await _post('/human-ranked/open', {'session': 's1'}, tables);

    // Then
    expect(tables.asked, 'open ann@x.co Ann 4');
  });

  test('a match of any other size is refused', () async {
    // When
    final reply = await _read(
      _post('/human-ranked/open', {'session': 's1', 'seats': 3}),
    );

    // Then
    expect(reply.$1, 400);
  });

  test('joining by code seats the signed-in player', () async {
    // Given
    final tables = _FakeTables();

    // When
    final reply = await _read(
      _post('/human-ranked/join', {'session': 's1', 'code': 'ABCD'}, tables),
    );

    // Then
    expect(reply.$1, 200);
    expect(reply.$2, {'code': 'ABCD', 'token': 'tok', 'seat': 2});
    expect(tables.asked, 'join ann@x.co Ann ABCD');
  });

  test('a player who is not signed in is refused', () async {
    // When
    final reply = await _read(
      _post('/human-ranked/join', {'session': 'no', 'code': 'ABCD'}),
    );

    // Then
    expect(reply.$1, 403);
  });

  test('no match at the code is not found', () async {
    // When
    final reply = await _read(
      _post('/human-ranked/join', {
        'session': 's1',
        'code': 'ZZZZ',
      }, _FakeTables(const NoSuchHumanRanked())),
    );

    // Then
    expect(reply.$1, 404);
  });

  test('a match with every seat taken is a conflict', () async {
    // When
    final reply = await _read(
      _post('/human-ranked/join', {
        'session': 's1',
        'code': 'ABCD',
      }, _FakeTables(const HumanRankedFull())),
    );

    // Then
    expect(reply.$1, 409);
  });

  test('a full server is unavailable', () async {
    // When
    final reply = await _read(
      _post('/human-ranked/open', {
        'session': 's1',
      }, _FakeTables(const HumanRankedTablesFull())),
    );

    // Then
    expect(reply.$1, 503);
  });

  test('other paths are left to other routes', () async {
    // When
    final reply = await _post('/ranked/play', {'session': 's1'});

    // Then
    expect(reply, isNull);
  });

  test('a signed-in player is told their current match', () async {
    // When
    final reply = await _read(
      HumanRankedRoutes(_FakeAccounts(), _FakeTables(), _FakeNames()).route(
        Request('GET', Uri.parse('http://x/human-ranked/current?session=s1')),
      ),
    );

    // Then
    expect(reply.$1, 200);
    expect(reply.$2, {'code': 'ABCD'});
  });

  test('asking for the current match signed out is refused', () async {
    // When
    final reply = await _read(
      HumanRankedRoutes(_FakeAccounts(), _FakeTables(), _FakeNames()).route(
        Request('GET', Uri.parse('http://x/human-ranked/current?session=no')),
      ),
    );

    // Then
    expect(reply.$1, 403);
  });

  test('the standings name each player, never their email', () async {
    // When
    final reply = await _read(
      HumanRankedRoutes(_FakeAccounts(), _FakeTables(), _FakeNames()).route(
        Request('GET', Uri.parse('http://x/human-ranked/standings?session=s1')),
      ),
    );

    // Then
    expect(reply.$1, 200);
    expect(reply.$2, {
      'rows': [
        {
          'place': 1,
          'name': 'Ann',
          'rating': 1516.25,
          'matches': 1,
          'isProvisional': true,
          'isMe': true,
        },
        {
          'place': 2,
          'name': 'A player',
          'rating': 1484.0,
          'matches': 6,
          'isProvisional': false,
          'isMe': false,
        },
      ],
    });
  });

  test('the standings signed out are refused', () async {
    // When
    final reply = await _read(
      HumanRankedRoutes(_FakeAccounts(), _FakeTables(), _FakeNames()).route(
        Request('GET', Uri.parse('http://x/human-ranked/standings?session=no')),
      ),
    );

    // Then
    expect(reply.$1, 403);
  });
}
