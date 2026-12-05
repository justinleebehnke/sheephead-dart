import 'dart:convert';

import 'package:sheephead_server/sheephead_server.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

class _FakeDesk implements ISignInDesk {
  @override
  Future<bool> request(Object? email) async => false;

  @override
  String? verify(String code) => null;

  @override
  String? emailFor(String session) =>
      session == 'session1' ? 'ann@example.com' : null;
}

class _FakeTraining implements ITrainingDesk {
  final saved = <String, Map<String, Object?>>{};

  @override
  Map<String, Object?>? progressFor(String email) => saved[email];

  @override
  bool save(String email, Object? progress) {
    if (progress is! Map<String, Object?>) return false;
    saved[email] = progress;
    return true;
  }
}

Future<(int, String)?> _send(Request request, [_FakeTraining? training]) async {
  final response = await TrainingRoutes(
    _FakeDesk(),
    training ?? _FakeTraining(),
  ).route(request);
  if (response == null) return null;
  return (response.statusCode, await response.readAsString());
}

Request _get(String session) =>
    Request('GET', Uri.parse('http://x/me/training?session=$session'));

Request _post(Object body) =>
    Request('POST', Uri.parse('http://x/me/training'), body: jsonEncode(body));

void main() {
  test('a signed-in player with nothing saved gets no progress', () async {
    // Then
    expect(await _send(_get('session1')), (200, '{"progress":null}'));
  });

  test('saved progress comes back', () async {
    // Given
    final training = _FakeTraining();
    await _send(
      _post({
        'session': 'session1',
        'progress': {'Ann': <String, Object?>{}},
      }),
      training,
    );

    // When
    final got = await _send(_get('session1'), training);

    // Then
    expect(got, (200, '{"progress":{"Ann":{}}}'));
  });

  test('saving progress the desk refuses is 400', () async {
    // When
    final got = await _send(_post({'session': 'session1', 'progress': 'x'}));

    // Then
    expect(got!.$1, 400);
  });

  test('without a session, reading is 404', () async {
    // Then
    expect((await _send(_get('nope')))!.$1, 404);
  });

  test('without a session, saving is 404', () async {
    // Then
    expect(
      (await _send(
        _post({'session': 'nope', 'progress': <String, Object?>{}}),
      ))!.$1,
      404,
    );
  });

  test('other paths are left to other routes', () async {
    // Then
    expect(await _send(Request('GET', Uri.parse('http://x/me'))), isNull);
  });
}
