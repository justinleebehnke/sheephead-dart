import 'package:sheephead_server/sheephead_server.dart';
import 'package:test/test.dart';

class _FakeScorer implements IAiScorer {
  final asked = <(int, int)>[];
  var each = 2;
  @override
  int aiPoints(int seed, int seat) {
    asked.add((seed, seat));
    return each;
  }
}

TournamentDto _tournament(String id) => TournamentDto(
  id: id,
  name: 'January',
  startsAt: '2027-01-09T00:00:00.000Z',
  endsAt: '2027-01-31T00:00:00.000Z',
  seeds: const [11, 12, 13, 14, 15],
);

void main() {
  test('the AI plays every hand from the seat the players have', () {
    // Given
    final scorer = _FakeScorer();

    // When
    final points = TournamentAi(
      'Our AI',
      scorer,
      MemoryRecordStore(),
    ).points(_tournament('jan'));

    // Then
    expect(scorer.asked, [(11, 0), (12, 1), (13, 2), (14, 3), (15, 0)]);
    expect(points, 10);
  });

  test('its score is kept, though a later AI would score otherwise', () {
    // Given
    final store = MemoryRecordStore();
    TournamentAi('Our AI', _FakeScorer(), store).points(_tournament('jan'));
    final newer = _FakeScorer()..each = 9;

    // When
    final points = TournamentAi(
      'Our AI',
      newer,
      store,
    ).points(_tournament('jan'));

    // Then
    expect(points, 10);
    expect(newer.asked, isEmpty);
  });

  test('another tournament is played afresh', () {
    // Given
    final scorer = _FakeScorer();
    final ai = TournamentAi('Our AI', scorer, MemoryRecordStore())
      ..points(_tournament('jan'));
    scorer.each = 1;

    // Then
    expect(ai.points(_tournament('feb')), 5);
  });
}
