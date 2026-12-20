import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';
import 'package:sheephead_server/sheephead_server.dart';
import 'package:test/test.dart';

class _FakeCoach implements IHindsightCoach {
  GameConfig? config;
  (int, int)? hand;
  List<CommandDto>? moves;

  @override
  List<CostlyMomentDto> costlyMoments(
    GameConfig config,
    int seed,
    int seat,
    List<CommandDto> moves,
  ) {
    this.config = config;
    hand = (seed, seat);
    this.moves = moves;
    return [
      CostlyMomentDto(
        decision: 0,
        played: moves.first,
        aiChoice: PassCommandDto(PlayerId(seat)),
        points: -14,
        inHindsight: -1,
        summary: 'Pass',
        reasons: const ['Too weak.'],
        trick: 4,
        table: const [Card(Suit.spades, Rank.ace)],
      ),
    ];
  }
}

const _hand = DailyHandDto(seed: 104, seat: 1, best: 0, ai: -1, novice: -9);

void main() {
  test('the player\'s moves are read as their seat\'s, and the hand looked '
      'back on under the daily rules', () {
    // Given
    final coach = _FakeCoach();

    // When
    CoachedHandReview(coach, const ProtocolCodec()).costlyMoments(_hand, [
      {'type': 'pick'},
    ]);

    // Then
    expect(coach.hand, (104, 1));
    expect(coach.moves!.single, isA<PickCommandDto>());
    expect((coach.moves!.single as PickCommandDto).playerId, PlayerId(1));
    expect(coach.config!.handsPerGame, 1);
    expect(coach.config!.allPass, AllPassRule.redeal);
  });

  test('each moment is told as the wire writes it', () {
    // When
    final moments = CoachedHandReview(_FakeCoach(), const ProtocolCodec())
        .costlyMoments(_hand, [
          {'type': 'pick'},
        ]);

    // Then
    expect(moments, [
      {
        'played': {'type': 'pick'},
        'ai': {'type': 'pass'},
        'points': -14,
        'inHindsight': -1,
        'summary': 'Pass',
        'reasons': ['Too weak.'],
        'trick': 4,
        'table': ['AS'],
      },
    ]);
  });

  test('a move that cannot be read leaves nothing to look back on', () {
    // When
    final moments = CoachedHandReview(
      _FakeCoach(),
      const ProtocolCodec(),
    ).costlyMoments(_hand, ['nonsense']);

    // Then
    expect(moments, isEmpty);
  });
}
