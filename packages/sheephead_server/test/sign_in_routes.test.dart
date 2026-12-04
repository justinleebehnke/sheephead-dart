import 'dart:convert';

import 'package:sheephead_server/sheephead_server.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

class _FakeDesk implements ISignInDesk {
  Object? asked;
  @override
  Future<bool> request(Object? email) async {
    asked = email;
    return email == 'ann@example.com';
  }

  @override
  String? verify(String code) => code == 'good' ? 'session1' : null;

  @override
  String? emailFor(String session) =>
      session == 'session1' ? 'ann@example.com' : null;
}

class _FakeNames implements INameDesk {
  final names = <String, String>{};
  @override
  String? nameFor(String email) => names[email];
  @override
  bool choose(String email, Object? name) {
    if (name != 'Ann') return false;
    names[email] = name as String;
    return true;
  }
}

Request _post(String path, Object body) =>
    Request('POST', Uri.parse('http://x/$path'), body: jsonEncode(body));

Future<(int, String)?> _send(Request request, [_FakeNames? names]) async {
  final response = await SignInRoutes(
    _FakeDesk(),
    names ?? _FakeNames(),
  ).route(request);
  if (response == null) return null;
  return (response.statusCode, await response.readAsString());
}

void main() {
  test('asking for a link with an email the desk takes is 200', () async {
    // Then
    expect(await _send(_post('login', {'email': 'ann@example.com'})), (
      200,
      '{"sent":true}',
    ));
  });

  test('an email the desk refuses is 400', () async {
    // Then
    expect((await _send(_post('login', {'email': 'nope'})))!.$1, 400);
  });

  test('a body with no email asks the desk about nothing', () async {
    // Given
    final desk = _FakeDesk();

    // When
    await SignInRoutes(desk, _FakeNames()).route(_post('login', 'junk'));

    // Then
    expect(desk.asked, isNull);
  });

  test('a good code is 200 with its session; any other is 403', () async {
    // Then
    expect(await _send(_post('login/verify', {'code': 'good'})), (
      200,
      '{"session":"session1"}',
    ));
    expect((await _send(_post('login/verify', {'code': 'bad'})))!.$1, 403);
    expect((await _send(_post('login/verify', {'code': 7})))!.$1, 403);
  });

  test('a session is 200 with its email; no session is 404', () async {
    // Then
    expect(
      await _send(Request('GET', Uri.parse('http://x/me?session=session1'))),
      (200, '{"email":"ann@example.com"}'),
    );
    expect(
      (await _send(Request('GET', Uri.parse('http://x/me?session=no'))))!.$1,
      404,
    );
  });

  test('a session with a name chosen is 200 with the name too', () async {
    // Given
    final names = _FakeNames()..names['ann@example.com'] = 'Ann';

    // Then
    expect(
      await _send(
        Request('GET', Uri.parse('http://x/me?session=session1')),
        names,
      ),
      (200, '{"email":"ann@example.com","name":"Ann"}'),
    );
  });

  test('choosing a name the desk takes is 200; one it refuses is 400; '
      'no session is 404', () async {
    // Given
    final names = _FakeNames();

    // When
    final taken = await _send(
      _post('me/name', {'session': 'session1', 'name': 'Ann'}),
      names,
    );

    // Then
    expect(taken, (200, '{"name":"Ann"}'));
    expect(names.names['ann@example.com'], 'Ann');
    expect(
      (await _send(_post('me/name', {'session': 'session1', 'name': 'x'})))!.$1,
      400,
    );
    expect(
      (await _send(_post('me/name', {'session': 'no', 'name': 'Ann'})))!.$1,
      404,
    );
  });

  test('other paths and methods are not sign-in routes', () async {
    // Then
    expect(await _send(Request('GET', Uri.parse('http://x/login'))), isNull);
    expect(await _send(_post('login/verify/x', {})), isNull);
    expect(await _send(_post('me', {})), isNull);
    expect(await _send(Request('GET', Uri.parse('http://x/tables'))), isNull);
  });

  test('answers are JSON', () async {
    // When
    final response = await SignInRoutes(
      _FakeDesk(),
      _FakeNames(),
    ).route(_post('login', {'email': 'ann@example.com'}));

    // Then
    expect(response!.headers['content-type'], 'application/json');
  });
}
