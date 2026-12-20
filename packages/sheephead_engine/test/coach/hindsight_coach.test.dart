import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

const _me = PlayerId(1);
const _pass = PassCommandDto(_me);
const _pick = PickCommandDto(_me);

ReplayedDecisionDto _decision({required bool isAsAi}) => ReplayedDecisionDto(
  played: isAsAi ? _pick : _pass,
  aiChoice: _pick,
  isAsAi: isAsAi,
  summary: 'Pick',
  reasons: const ['Strong trump.'],
  trick: 4,
  table: const [Card(Suit.spades, Rank.ace)],
);

/// The player's hand scores [points]; trying the AI's choice at one
/// decision (the player's own moves kept after it) scores what
/// [ifSwitched] says.
class _FakeReplayer implements IHandReplayer {
  _FakeReplayer(this.decisions, this.points, this.ifSwitched);
  final List<ReplayedDecisionDto> decisions;
  final int points;
  final Map<int, int> ifSwitched;
  final switchedAt = <int>[];

  @override
  HandReplayDto replay(
    GameConfig config,
    int seed,
    int seat,
    List<CommandDto> moves, {
    int? switchAt,
    int? onlyAt,
  }) {
    if (onlyAt == null) {
      return HandReplayDto(points: points, decisions: decisions);
    }
    switchedAt.add(onlyAt);
    return HandReplayDto(points: ifSwitched[onlyAt]!, decisions: const []);
  }
}

List<CostlyMomentDto> _moments(_FakeReplayer replayer) => HindsightCoach(
  replayer,
).costlyMoments(GameConfig.daily(), 7, 1, const [_pass]);

void main() {
  test('a hand played as the AI would has no costly moments', () {
    // Given
    final replayer = _FakeReplayer(
      [_decision(isAsAi: true), _decision(isAsAi: true)],
      3,
      {},
    );

    // When
    final moments = _moments(replayer);

    // Then
    expect(moments, isEmpty);
    expect(replayer.switchedAt, isEmpty);
  });

  test(
    'a choice the AI would not make, that cost 2 or more, is a costly '
    'moment: what was played, what the AI chose and why, and both scores',
    () {
      // Given
      final replayer = _FakeReplayer([_decision(isAsAi: false)], -4, {0: 2});

      // When
      final moment = _moments(replayer).single;

      // Then
      expect(moment.decision, 0);
      expect(moment.played, same(_pass));
      expect(moment.aiChoice, same(_pick));
      expect([moment.points, moment.inHindsight], [-4, 2]);
      expect(moment.trick, 4);
      expect(moment.table, const [Card(Suit.spades, Rank.ace)]);
      expect(
        [moment.summary, moment.reasons],
        [
          'Pick',
          ['Strong trump.'],
        ],
      );
    },
  );

  test('a choice that cost less than 2 is not a costly moment', () {
    // Given
    final replayer = _FakeReplayer([_decision(isAsAi: false)], 1, {0: 2});

    // Then
    expect(_moments(replayer), isEmpty);
  });

  test('a choice that cost exactly 2 is one', () {
    // Given
    final replayer = _FakeReplayer([_decision(isAsAi: false)], 0, {0: 2});

    // Then
    expect(_moments(replayer), hasLength(1));
  });

  test('a choice the AI\'s line would have done worse on is no mistake', () {
    // Given
    final replayer = _FakeReplayer([_decision(isAsAi: false)], 3, {0: -6});

    // Then
    expect(_moments(replayer), isEmpty);
  });

  test('at most three moments, the costliest first', () {
    // Given
    final replayer = _FakeReplayer(
      [for (var i = 0; i < 5; i++) _decision(isAsAi: false)],
      0,
      {0: 2, 1: 9, 2: 4, 3: 3, 4: 6},
    );

    // When
    final moments = _moments(replayer);

    // Then
    expect(moments.map((m) => m.decision), [1, 4, 2]);
  });
}
