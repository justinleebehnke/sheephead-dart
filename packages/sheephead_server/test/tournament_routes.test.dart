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

class _FakeDesk implements ITournamentDesk {
  (String, Object?)? created;
  @override
  bool create(String token, Object? json) {
    created = (token, json);
    return token == 'admin';
  }

  @override
  TournamentDto? current() => null;
}

class _FakeTables implements ITournamentTables {
  TournamentPlayResult result = const TournamentSeat(
    code: 'T1',
    token: 'tok',
    seat: 2,
    hand: 7,
  );
  TournamentProgressDto? progressed = const TournamentProgressDto(
    name: 'January',
    endsAt: '2027-01-31T00:00:00.000Z',
    isOpen: true,
    length: 80,
    played: 6,
    points: -4,
  );

  @override
  TournamentPlayResult play(String email) => result;

  @override
  TournamentProgressDto? progress(String email) => progressed;

  @override
  List<TournamentStandingRowDto> standings(String email) => const [
    TournamentStandingRowDto(
      place: 1,
      email: 'bo@x.co',
      played: 80,
      points: 31,
      isMe: false,
    ),
    TournamentStandingRowDto(
      place: 2,
      email: 'ann@x.co',
      played: 6,
      points: -4,
      isMe: true,
    ),
    TournamentStandingRowDto(
      place: 3,
      email: '',
      played: 80,
      points: -9,
      isMe: false,
      aiName: 'Our AI',
    ),
  ];
}

Future<(int, String)?> _send(
  Request request, {
  _FakeTables? tables,
  _FakeDesk? desk,
}) async {
  final response = await TournamentRoutes(
    _FakeAccounts(),
    desk ?? _FakeDesk(),
    tables ?? _FakeTables(),
    _FakeNames(),
  ).route(request);
  if (response == null) return null;
  return (response.statusCode, await response.readAsString());
}

Request _get(String path) => Request('GET', Uri.parse('http://x/$path'));
Request _post(String path, Object body) =>
    Request('POST', Uri.parse('http://x/$path'), body: jsonEncode(body));

void main() {
  test('the maintainer creates a tournament; anyone else is refused', () async {
    // Given
    final desk = _FakeDesk();

    // When
    final taken = await _send(
      _post('tournaments?token=admin', {'id': 'jan'}),
      desk: desk,
    );
    final refused = await _send(
      _post('tournaments?token=guess', {'id': 'jan'}),
      desk: desk,
    );

    // Then
    expect(taken, (200, '{"taken":true}'));
    expect(refused!.$1, 403);
    expect(desk.created!.$2, {'id': 'jan'});
  });

  test('a signed-in player sees their progress in the tournament', () async {
    // Then
    expect(await _send(_get('tournament?session=s1')), (
      200,
      '{"name":"January","endsAt":"2027-01-31T00:00:00.000Z",'
          '"isOpen":true,"length":80,"played":6,"points":-4}',
    ));
  });

  test('with no tournament, there is none to see', () async {
    // Then
    expect(
      (await _send(
        _get('tournament?session=s1'),
        tables: _FakeTables()..progressed = null,
      ))!.$1,
      404,
    );
  });

  test('a signed-in player is seated at their next hand', () async {
    // Then
    expect(await _send(_post('tournament/play', {'session': 's1'})), (
      200,
      '{"code":"T1","token":"tok","seat":2,"hand":7}',
    ));
  });

  test('a player is told why they cannot play', () async {
    // Given
    Future<int> statusFor(TournamentPlayResult result) async => (await _send(
      _post('tournament/play', {'session': 's1'}),
      tables: _FakeTables()..result = result,
    ))!.$1;

    // Then
    expect(
      [
        await statusFor(const NoTournament()),
        await statusFor(const TournamentClosed()),
        await statusFor(const TournamentFinished()),
        await statusFor(const TournamentTablesFull()),
      ],
      [404, 409, 409, 503],
    );
  });

  test('the standings show players by name, and an AI by its own', () async {
    // Then
    expect(await _send(_get('tournament/standings?session=s1')), (
      200,
      '{"rows":[{"place":1,"name":"Bo","played":80,"points":31,'
          '"isMe":false},{"place":2,"name":"A player","played":6,'
          '"points":-4,"isMe":true},{"place":3,"name":"Our AI",'
          '"played":80,"points":-9,"isMe":false}]}',
    ));
  });

  test('someone not signed in is refused everything but creating', () async {
    // Then
    expect(
      [
        (await _send(_get('tournament?session=no')))!.$1,
        (await _send(_post('tournament/play', {'session': 'no'})))!.$1,
        (await _send(_get('tournament/standings?session=no')))!.$1,
      ],
      [403, 403, 403],
    );
  });

  test('other paths are not the tournament\'s', () async {
    // Then
    expect(await _send(_get('ranked/match')), isNull);
  });
}
