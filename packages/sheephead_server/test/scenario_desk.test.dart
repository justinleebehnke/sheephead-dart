import 'package:sheephead_protocol/sheephead_protocol.dart';
import 'package:sheephead_server/sheephead_server.dart';
import 'package:test/test.dart';

class _FakeClock implements IClock {
  @override
  DateTime now() => DateTime.utc(2026, 12, 4, 10);
}

Map<String, Object?> _scenario(int seed) => {
  'seed': seed,
  'seat': seed % 4,
  'decision': 2,
  'aiChoice': {'type': 'pass'},
  'better': {'type': 'pick'},
  'aiPoints': -6,
  'betterPoints': 12,
  'lookAhead': 'mistake',
};

Map<String, Object?> _file(List<int> seeds, {String ai = 'v9.1'}) => {
  'aiVersion': ai,
  'scenarios': [for (final s in seeds) _scenario(s)],
};

ScenarioAnswerDto _answer(int seed, {String opinion = 'wrong'}) =>
    ScenarioAnswerDto(
      seed: seed,
      decision: 2,
      choice: const {'type': 'pick'},
      opinion: opinion,
      note: 'The blind was likely trump.',
    );

void main() {
  late MemoryRecordStore files;
  late MemoryRecordStore answers;
  late ScenarioDesk desk;

  setUp(() {
    files = MemoryRecordStore();
    answers = MemoryRecordStore();
    desk = ScenarioDesk(
      files,
      answers,
      _FakeClock(),
      const ScenarioCodec(ProtocolCodec()),
      adminToken: 'k',
    );
  });

  test('the maintainer\'s scenario file is kept', () {
    // When
    final taken = desk.upload('k', _file([1]));

    // Then
    expect(taken, isTrue);
    expect(files.all(), hasLength(1));
  });

  test('anyone else\'s upload, or one that is not a scenario file, is '
      'refused', () {
    // When
    final wrongToken = desk.upload('nope', _file([1]));
    final notAFile = desk.upload('k', {'date': '2026-12-04'});

    // Then
    expect([wrongToken, notAFile], [false, false]);
    expect(files.all(), isEmpty);
  });

  test('with no scenarios there is nothing to review', () {
    // Then
    expect(desk.next('a@b.c'), isNull);
  });

  test('a player is given a scenario to review', () {
    // Given
    desk.upload('k', _file([7]));

    // When
    final next = desk.next('a@b.c')!;

    // Then
    expect((next.seed, next.seat, next.decision), (7, 3, 2));
  });

  test('a scenario a player has answered is never given to them again', () {
    // Given
    desk.upload('k', _file([7, 8]));
    desk.answer('a@b.c', _answer(7));

    // When
    final next = desk.next('a@b.c')!;

    // Then
    expect(next.seed, 8);
  });

  test('once a player has answered every scenario there is nothing left '
      'for them', () {
    // Given
    desk.upload('k', _file([7]));
    desk.answer('a@b.c', _answer(7));

    // Then
    expect(desk.next('a@b.c'), isNull);
  });

  test('the scenario with the fewest answers comes first, so answers '
      'spread over them all', () {
    // Given: seed 7 has an answer, 8 has none
    desk.upload('k', _file([7, 8]));
    desk.answer('x@y.z', _answer(7));

    // When
    final next = desk.next('a@b.c')!;

    // Then
    expect(next.seed, 8);
  });

  test('scenarios from every file uploaded are reviewed', () {
    // Given
    desk.upload('k', _file([7]));
    desk.upload('k', _file([8]));
    desk.answer('a@b.c', _answer(7));

    // When
    final next = desk.next('a@b.c')!;

    // Then
    expect(next.seed, 8);
  });

  test('an answer is kept with the player, their choice, opinion and note, '
      'and gives back the scenario, impact and all', () {
    // Given
    desk.upload('k', _file([7]));

    // When
    final scenario = desk.answer('a@b.c', _answer(7))!;

    // Then
    expect(scenario.betterPoints - scenario.aiPoints, 18);
    expect(answers.all().single, {
      'email': 'a@b.c',
      'seed': 7,
      'decision': 2,
      'aiVersion': 'v9.1',
      'lookAhead': 'mistake',
      'choice': {'type': 'pick'},
      'opinion': 'wrong',
      'note': 'The blind was likely trump.',
      'revision': 0,
      'at': '2026-12-04T10:00:00.000Z',
    });
  });

  test('an answer to an unknown scenario, or an opinion that is not one '
      'of the choices, is refused', () {
    // Given
    desk.upload('k', _file([7]));

    // When
    final unknown = desk.answer('x@y.z', _answer(99));
    final odd = desk.answer('x@y.z', _answer(7, opinion: 'meh'));

    // Then
    expect([unknown, odd], [null, null]);
    expect(answers.all(), isEmpty);
  });

  test('a player may answer a scenario again, on second thought: the new '
      'answer is kept beside the first and marked as a revision', () {
    // Given
    desk.upload('k', _file([7]));
    desk.answer('a@b.c', _answer(7, opinion: 'unsure'));

    // When
    final again = desk.answer('a@b.c', _answer(7, opinion: 'mine'));

    // Then
    expect(again, isNotNull);
    expect([for (final a in answers.all()) a['revision']], [0, 1]);
  });

  test('once a newer AI\'s scenarios are uploaded, the older AI\'s are no '
      'longer given out', () {
    // Given
    desk.upload('k', _file([7, 8]));
    desk.upload('k', _file([9], ai: 'v11'));
    desk.answer('a@b.c', _answer(9));

    // When
    final next = desk.next('a@b.c');

    // Then
    expect(next, isNull);
  });

  test('an older AI\'s scenario a player answered stays among their '
      'answers', () {
    // Given
    desk.upload('k', _file([7]));
    desk.answer('a@b.c', _answer(7));
    desk.upload('k', _file([9], ai: 'v11'));

    // When
    final mine = desk.mine('a@b.c');

    // Then
    expect([for (final m in mine) m.scenario.seed], [7]);
  });

  test('a player\'s answers come back newest first, the latest for each '
      'scenario only, with the scenario to watch again', () {
    // Given
    desk.upload('k', _file([7, 8]));
    desk.answer('a@b.c', _answer(7, opinion: 'unsure'));
    desk.answer('a@b.c', _answer(8, opinion: 'ai'));
    desk.answer('a@b.c', _answer(7, opinion: 'mine'));
    desk.answer('x@y.z', _answer(8, opinion: 'agree'));

    // When
    final mine = desk.mine('a@b.c');

    // Then
    expect(
      [for (final m in mine) (m.scenario.seed, m.answer.opinion)],
      [(7, 'mine'), (8, 'ai')],
    );
  });

  test('every opinion offered is taken: the AI\'s choice is better, mine '
      'is, can\'t tell, agree; and the first wording, luck and wrong', () {
    // Given
    desk.upload('k', _file([1, 2, 3, 4, 5, 6]));

    // When
    final taken = [
      desk.answer('a@b.c', _answer(1, opinion: 'luck')),
      desk.answer('a@b.c', _answer(2, opinion: 'wrong')),
      desk.answer('a@b.c', _answer(3, opinion: 'unsure')),
      desk.answer('a@b.c', _answer(4, opinion: 'agree')),
      desk.answer('a@b.c', _answer(5, opinion: 'ai')),
      desk.answer('a@b.c', _answer(6, opinion: 'mine')),
    ];

    // Then
    expect(taken, everyElement(isNotNull));
  });

  test('the maintainer can read every answer; no one else can', () {
    // Given
    desk.upload('k', _file([7]));
    desk.answer('a@b.c', _answer(7));

    // Then
    expect(desk.answers('k'), hasLength(1));
    expect(desk.answers('nope'), isNull);
  });
}
