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
        '{"length":20,"hands":[{"points":3,"ai":1,"vsAi":2,"hasLeft":true}]}',
      ),
    );
    expect(
      (await _send(
        Request('GET', Uri.parse('http://x/ranked/match?session=no')),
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
