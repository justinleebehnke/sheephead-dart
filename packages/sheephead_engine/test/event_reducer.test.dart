import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_engine/src/event.dart';
import 'package:sheephead_engine/src/event_reducer.dart';
import 'package:sheephead_engine/src/hand_outcome.dart';
import 'package:sheephead_engine/src/hand_scorer.interface.dart';
import 'package:sheephead_engine/src/leaster_scorer.dart';
import 'package:sheephead_engine/src/master_game_state.dart';
import 'package:sheephead_engine/src/seat_order.dart';
import 'package:test/test.dart';

class _FakeScorer implements IHandScorer {
  _FakeScorer({required this.isTied});

  final bool isTied;

  @override
  HandOutcome score(MasterGameState state) => HandOutcome(
    points: const [0, 0, 0, 0],
    pickingSideCardPoints: 60,
    pickingSideTricks: TricksTaken.all,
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
        LeasterScorer(
          config ?? GameConfig.spitzer4(),
          SeatOrder(config ?? GameConfig.spitzer4()),
        ),
        SeatOrder(config ?? GameConfig.spitzer4()),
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

    test('tells how many of the tricks the picking side took', () {
      final state = reducer(
        isTied: true,
      ).apply(lastTrickTaken(), const TrickCollectedEvent());

      expect(state.pickingSideTricks, TricksTaken.all);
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

  group('a trick the engine plays itself', () {
    /// Seat 2 has just taken the fourth trick; two cards each remain.
    MasterGameState fourthTrickTaken() => MasterGameState(
      phase: InternalPhase.trickResult,
      hands: [
        [
          const Card(Suit.hearts, Rank.nine),
          const Card(Suit.hearts, Rank.king),
        ],
        [
          const Card(Suit.spades, Rank.nine),
          const Card(Suit.spades, Rank.king),
        ],
        [
          const Card(Suit.clubs, Rank.queen),
          const Card(Suit.diamonds, Rank.seven),
        ],
        [const Card(Suit.clubs, Rank.nine), const Card(Suit.clubs, Rank.king)],
      ],
      completedTricks: [
        for (var i = 0; i < 4; i++)
          const CompletedTrick(plays: [], winnerIndex: 2, points: 0),
      ],
    );

    List<TrickPlay> fifthTrick() => [
      TrickPlay(playerIndex: 2, card: const Card(Suit.clubs, Rank.queen)),
      TrickPlay(playerIndex: 3, card: const Card(Suit.clubs, Rank.nine)),
      TrickPlay(playerIndex: 0, card: const Card(Suit.hearts, Rank.nine)),
      TrickPlay(playerIndex: 1, card: const Card(Suit.spades, Rank.nine)),
    ];

    test('collects the last trick and shows the next one taken', () {
      // Given
      final state = fourthTrickTaken();

      // When
      final next = reducer(
        isTied: false,
      ).apply(state, TrickAutoPlayedEvent(plays: fifthTrick()));

      // Then
      expect(next.phase, InternalPhase.trickResult);
      expect(next.completedTricks, hasLength(5));
      expect(next.completedTricks.last.winnerIndex, 2);
      expect(next.hands.map((h) => h.length), [1, 1, 1, 1]);
    });

    test('remembers who laid down', () {
      // Given
      final state = fourthTrickTaken();

      // When
      final next = reducer(isTied: false).apply(
        state,
        TrickAutoPlayedEvent(plays: fifthTrick(), layingDownIndex: 2),
      );

      // Then
      expect(next.layingDownIndex, 2);
    });
  });
}
