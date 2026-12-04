import 'dart:convert';

import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';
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

const _scenario = ScenarioDto(
  seed: 7,
  seat: 3,
  decision: 2,
  aiChoice: PassCommandDto(PlayerId(3)),
  better: PickCommandDto(PlayerId(3)),
  aiPoints: -6,
  betterPoints: 12,
);

class _FakeDesk implements IScenarioDesk {
  ScenarioDto? toGive = _scenario;
  ScenarioAnswerDto? answered;
  String? uploadedWith;

  @override
  bool upload(String token, Object? json) {
    uploadedWith = token;
    return token == 'k';
  }

  @override
  ScenarioDto? next(String email) => toGive;

  @override
  ScenarioDto? answer(String email, ScenarioAnswerDto answer) {
    answered = answer;
    return answer.opinion == 'meh' ? null : _scenario;
  }

  @override
  List<MyScenarioAnswerDto> mine(String email) => [
    const MyScenarioAnswerDto(
      scenario: _scenario,
      answer: ScenarioAnswerDto(
        seed: 7,
        decision: 2,
        choice: {'type': 'pick'},
        opinion: 'unsure',
        note: 'Hmm.',
      ),
      at: '2026-12-04T10:00:00.000Z',
    ),
  ];

  @override
  List<Map<String, Object?>>? answers(String token) => token == 'k'
      ? [
          {'opinion': 'wrong'},
        ]
      : null;
}

Future<(int, Map<String, Object?>)?> _send(
  _FakeDesk desk,
  Request request,
) async {
  final response = await ScenarioRoutes(
    _FakeAccounts(),
    desk,
    const ProtocolCodec(),
  ).route(request);
  if (response == null) return null;
  final body = jsonDecode(await response.readAsString());
  return (response.statusCode, body as Map<String, Object?>);
}

Request _get(String path) => Request('GET', Uri.parse('http://x/$path'));

Request _post(String path, Object body) =>
    Request('POST', Uri.parse('http://x/$path'), body: jsonEncode(body));

Map<String, Object?> _answer({String opinion = 'wrong'}) => {
  'session': 's1',
  'seed': 7,
  'decision': 2,
  'choice': {'type': 'pick'},
  'opinion': opinion,
  'note': 'Blind looked rich.',
};

void main() {
  test('a signed-in player is given the scenario to watch and the AI\'s '
      'choice, but not what it cost', () async {
    // When
    final (status, body) = (await _send(
      _FakeDesk(),
      _get('scenarios/next?session=s1'),
    ))!;

    // Then
    expect(status, 200);
    expect(body, {
      'seed': 7,
      'seat': 3,
      'decision': 2,
      'aiChoice': {'type': 'pass'},
    });
  });

  test('a player who is not signed in is turned away', () async {
    // When
    final next = await _send(_FakeDesk(), _get('scenarios/next?session=no'));
    final answer = await _send(
      _FakeDesk(),
      _post('scenarios/answer', {..._answer(), 'session': 'no'}),
    );

    // Then
    expect([next!.$1, answer!.$1], [403, 403]);
  });

  test('with nothing left to review the player is told so', () async {
    // Given
    final desk = _FakeDesk()..toGive = null;

    // When
    final (status, _) = (await _send(desk, _get('scenarios/next?session=s1')))!;

    // Then
    expect(status, 404);
  });

  test('an answer is passed on, and the better choice and both scores come '
      'back', () async {
    // Given
    final desk = _FakeDesk();

    // When
    final (status, body) = (await _send(
      desk,
      _post('scenarios/answer', _answer()),
    ))!;

    // Then
    expect(status, 200);
    expect(body, {
      'better': {'type': 'pick'},
      'aiPoints': -6,
      'betterPoints': 12,
    });
    expect(desk.answered!.seed, 7);
    expect(desk.answered!.decision, 2);
    expect(desk.answered!.choice, {'type': 'pick'});
    expect(desk.answered!.opinion, 'wrong');
    expect(desk.answered!.note, 'Blind looked rich.');
  });

  test('a refused or malformed answer is a bad request', () async {
    // When
    final refused = await _send(
      _FakeDesk(),
      _post('scenarios/answer', _answer(opinion: 'meh')),
    );
    final malformed = await _send(
      _FakeDesk(),
      _post('scenarios/answer', {'session': 's1', 'seed': 'x'}),
    );

    // Then
    expect([refused!.$1, malformed!.$1], [400, 400]);
  });

  test('the maintainer uploads a scenario file with their token', () async {
    // Given
    final desk = _FakeDesk();

    // When
    final taken = await _send(desk, _post('scenarios?token=k', {}));
    final refused = await _send(desk, _post('scenarios?token=no', {}));

    // Then
    expect([taken!.$1, refused!.$1], [200, 403]);
  });

  test('the maintainer reads every answer with their token', () async {
    // When
    final read = await _send(_FakeDesk(), _get('scenarios/answers?token=k'));
    final refused = await _send(
      _FakeDesk(),
      _get('scenarios/answers?token=no'),
    );

    // Then
    expect(read!.$2['answers'], [
      {'opinion': 'wrong'},
    ]);
    expect(refused!.$1, 404);
  });

  test('a signed-in player gets back their answers, with each scenario to '
      'watch again, but not what it cost', () async {
    // When
    final (status, body) = (await _send(
      _FakeDesk(),
      _get('scenarios/mine?session=s1'),
    ))!;
    final refused = await _send(_FakeDesk(), _get('scenarios/mine?session=no'));

    // Then
    expect(status, 200);
    expect(body['answers'], [
      {
        'seed': 7,
        'seat': 3,
        'decision': 2,
        'aiChoice': {'type': 'pass'},
        'choice': {'type': 'pick'},
        'opinion': 'unsure',
        'note': 'Hmm.',
        'at': '2026-12-04T10:00:00.000Z',
      },
    ]);
    expect(refused!.$1, 403);
  });

  test('other paths are not these routes', () async {
    // Then
    expect(await _send(_FakeDesk(), _get('daily')), isNull);
  });
}
