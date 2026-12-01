import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_engine/src/event.dart';
import 'package:sheephead_engine/src/lay_down_judge.interface.dart';
import 'package:sheephead_engine/src/master_game_state.dart';
import 'package:sheephead_engine/src/trick_auto_player.dart';
import 'package:sheephead_engine/src/seat_order.dart';
import 'package:test/test.dart';

import 'support/cards.dart';

class _FakeJudge implements ILayDownJudge {
  _FakeJudge(this.seat);
  final int? seat;

  @override
  int? layingDown(MasterGameState state) => seat;
}

void main() {
  const trump = TrumpEvaluator(TrumpOrders.spitzer);
  const rules = FollowSuitRules(trump);

  TrickAutoPlayer autoPlayer({
    bool lastTrick = false,
    bool layDown = false,
    int? judged,
  }) => TrickAutoPlayer(
    GameConfig.spitzer4(
      isLastTrickAutoPlayed: lastTrick,
      isAutoLayDown: layDown,
    ),
    rules,
    _FakeJudge(judged),
    SeatOrder(GameConfig.spitzer4()),
  );

  /// Seat 2 has just taken trick number [taken].
  MasterGameState trickTaken(int taken, List<String> hands) => MasterGameState(
    phase: InternalPhase.trickResult,
    hands: [for (final h in hands) cards(h)],
    completedTricks: [
      for (var i = 0; i < taken; i++)
        const CompletedTrick(plays: [], winnerIndex: 2, points: 0),
    ],
  );

  final lastTrick = trickTaken(5, ['9H', '9S', 'QC', 'KC']);
  final twoLeft = trickTaken(4, ['9H AH', 'KS 9S', 'QC 7D', '9C KC']);

  String played(TrickAutoPlayedEvent? event) => [
    for (final p in event!.plays) '${p.playerIndex}:${p.card.label}',
  ].join(' ');

  test('with both settings off, the engine plays nothing itself', () {
    // When
    final event = autoPlayer(judged: 2).next(lastTrick);

    // Then
    expect(event, isNull);
  });

  group('auto-play last trick', () {
    test('plays everyone\'s last card, the winner leading', () {
      // When
      final event = autoPlayer(lastTrick: true).next(lastTrick);

      // Then
      expect(played(event), '2:Q♣ 3:K♣ 0:9♥ 1:9♠');
      expect(event!.layingDownIndex, isNull);
    });

    test('waits for the last trick', () {
      // When
      final event = autoPlayer(lastTrick: true).next(twoLeft);

      // Then
      expect(event, isNull);
    });

    test('has nothing to play once the hand is over', () {
      // Given
      final handOver = trickTaken(6, ['', '', '', '']);

      // When
      final event = autoPlayer(
        lastTrick: true,
        layDown: true,
        judged: 2,
      ).next(handOver);

      // Then
      expect(event, isNull);
    });
  });

  group('auto lay down', () {
    test('plays the next trick, each player\'s first legal card, and names '
        'who laid down', () {
      // When
      final event = autoPlayer(layDown: true, judged: 2).next(twoLeft);

      // Then
      expect(played(event), '2:Q♣ 3:9♣ 0:9♥ 1:K♠');
      expect(event!.layingDownIndex, 2);
    });

    test('plays nothing while nobody is certain', () {
      // When
      final event = autoPlayer(layDown: true).next(twoLeft);

      // Then
      expect(event, isNull);
    });

    test('plays nothing when the setting is off', () {
      // When
      final event = autoPlayer(lastTrick: true, judged: 2).next(twoLeft);

      // Then
      expect(event, isNull);
    });
  });
}
