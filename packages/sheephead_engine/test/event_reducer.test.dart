import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_engine/src/event.dart';
import 'package:sheephead_engine/src/event_reducer.dart';
import 'package:sheephead_engine/src/hand_outcome.dart';
import 'package:sheephead_engine/src/hand_scorer.interface.dart';
import 'package:sheephead_engine/src/leaster_scorer.dart';
import 'package:sheephead_engine/src/master_game_state.dart';
import 'package:test/test.dart';

class _FakeScorer implements IHandScorer {
  _FakeScorer({required this.isTied});

  final bool isTied;

  @override
  HandOutcome score(MasterGameState state) => HandOutcome(
    points: const [0, 0, 0, 0],
    pickingSideCardPoints: 60,
    isNoTrickPenalty: false,
    isTiedHand: isTied,
  );
}

void main() {
  const trump = TrumpEvaluator(TrumpOrders.spitzer);

  EventReducer reducer({required bool isTied, GameConfig? config}) =>
      EventReducer(
        config ?? GameConfig.spitzer4(),
        const TrickResolver(trump),
        trump,
        _FakeScorer(isTied: isTied),
        LeasterScorer(config ?? GameConfig.spitzer4()),
      );

  /// The last trick of a hand has just been taken.
  MasterGameState lastTrickTaken({int pendingDoubles = 0}) => MasterGameState(
    phase: InternalPhase.trickResult,
    totals: const [0, 0, 0, 0],
    pendingDoubles: pendingDoubles,
    isDoublesHand: pendingDoubles > 0,
    completedTricks: List.filled(
      6,
      const CompletedTrick(plays: [], winnerIndex: 0, points: 0),
    ),
  );

  group('a hand that ends 60/60', () {
    test('is announced in its result', () {
      final state = reducer(
        isTied: true,
      ).apply(lastTrickTaken(), const TrickCollectedEvent());

      expect(state.isTiedHand, isTrue);
    });

    test('queues a round of doubles starting with the next hand', () {
      final state = reducer(
        isTied: true,
      ).apply(lastTrickTaken(), const TrickCollectedEvent());

      expect(state.pendingDoubles, 4);
    });

    test('queues the round behind a doubles hand being played', () {
      final state = reducer(
        isTied: true,
      ).apply(lastTrickTaken(pendingDoubles: 2), const TrickCollectedEvent());

      expect(state.pendingDoubles, 1 + 4);
    });

    test('queues nothing when the rule is off', () {
      final state = reducer(
        isTied: true,
        config: GameConfig.spitzer4(isTiedHandRoundOfDoubles: false),
      ).apply(lastTrickTaken(), const TrickCollectedEvent());

      expect(state.pendingDoubles, 0);
    });
  });

  test('any other result queues nothing', () {
    final state = reducer(
      isTied: false,
    ).apply(lastTrickTaken(), const TrickCollectedEvent());

    expect(state.pendingDoubles, 0);
    expect(state.isTiedHand, isFalse);
  });
}
