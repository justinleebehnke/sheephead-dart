import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_engine/src/lay_down_judge.dart';
import 'package:sheephead_engine/src/master_game_state.dart';
import 'package:test/test.dart';

import 'support/cards.dart';

void main() {
  final config = GameConfig.spitzer4();
  final trump = TrumpEvaluator(config.trumpOrder);
  final judge = LayDownJudge(config, TrickResolver(trump), trump);

  /// A trick has just been taken by [winner]. [played] is every card played
  /// so far this hand, four to a trick; [hands] are what each seat still
  /// holds (only the seat being judged matters).
  MasterGameState trickTaken({
    required int winner,
    required String played,
    required Map<int, String> hands,
    int? picker,
    String buried = '',
  }) {
    final playedCards = cards(played);
    return MasterGameState(
      phase: InternalPhase.trickResult,
      hands: [for (var seat = 0; seat < 4; seat++) cards(hands[seat] ?? '')],
      pickerIndex: picker,
      buriedCards: cards(buried),
      completedTricks: [
        for (var i = 0; i < playedCards.length; i += 4)
          CompletedTrick(
            plays: [
              for (var j = i; j < i + 4 && j < playedCards.length; j++)
                TrickPlay(playerIndex: j % 4, card: playedCards[j]),
            ],
            winnerIndex: winner,
            points: 0,
          ),
      ],
    );
  }

  test('nobody lays down while a card still out could take a trick', () {
    // Given
    final state = trickTaken(
      winner: 3,
      played: 'AC 10C KC 9C',
      hands: {3: 'QC 7D QS QH QD JS'},
    );

    // When
    final seat = judge.layingDown(state);

    // Then
    expect(seat, isNull, reason: 'the J♣ is still out');
  });

  test('on lead with the six highest trump, a player lays down', () {
    // Given
    final state = trickTaken(
      winner: 3,
      played: 'AC 10C KC 9C',
      hands: {3: 'QC 7D QS QH QD JC'},
    );

    // When
    final seat = judge.layingDown(state);

    // Then
    expect(seat, 3);
  });

  test('not on lead, a hand of trump above every trump still out lays '
      'down', () {
    // Given
    final state = trickTaken(
      winner: 0,
      played: 'AC 10C KC 9C',
      hands: {2: 'QC 7D QS QH QD JC'},
    );

    // When
    final seat = judge.layingDown(state);

    // Then
    expect(seat, 2);
  });

  group('a fail ace', () {
    const allTrumpPlayed = 'QC 7D QS QH QD JC JS JH JD AD 10D KD 9D 8D AC AS';

    test('is boss on lead once no trump is still out', () {
      // Given
      final state = trickTaken(
        winner: 0,
        played: allTrumpPlayed,
        hands: {0: 'AH 10H'},
      );

      // When
      final seat = judge.layingDown(state);

      // Then
      expect(seat, 0);
    });

    test('is not boss off lead: a different suit may be led', () {
      // Given
      final state = trickTaken(
        winner: 1,
        played: allTrumpPlayed,
        hands: {0: 'AH 10H'},
      );

      // When
      final seat = judge.layingDown(state);

      // Then
      expect(seat, isNull);
    });

    test('is not boss on lead while a trump is still out', () {
      // Given
      final state = trickTaken(
        winner: 0,
        played: 'QC 7D QS QH QD JC JS JH JD AD 10D KD 9D AC AS 10S',
        hands: {0: 'AH 10H'},
      );

      // When
      final seat = judge.layingDown(state);

      // Then
      expect(seat, isNull, reason: 'the 8♦ is still out');
    });
  });

  group('the bury', () {
    const played = 'AC 10C KC 9C';

    test('counts as seen by the picker who buried it', () {
      // Given
      final state = trickTaken(
        winner: 1,
        played: played,
        hands: {1: 'QS QH QD JC JS'},
        picker: 1,
        buried: 'QC 7D',
      );

      // When
      final seat = judge.layingDown(state);

      // Then
      expect(seat, 1);
    });

    test('is unseen by a defender, who cannot lay down on it', () {
      // Given
      final state = trickTaken(
        winner: 2,
        played: played,
        hands: {2: 'QS QH QD JC JS'},
        picker: 1,
        buried: 'QC 7D',
      );

      // When
      final seat = judge.layingDown(state);

      // Then
      expect(seat, isNull);
    });
  });

  test('a player with no cards left does not lay down', () {
    // Given
    final state = trickTaken(
      winner: 0,
      played:
          'QC 7D QS QH QD JC JS JH JD AD 10D KD 9D 8D AC AS '
          '10C KC 9C 10S KS 9S AH 10H',
      hands: const {},
    );

    // When
    final seat = judge.layingDown(state);

    // Then
    expect(seat, isNull);
  });
}
