import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

import '../support/cards.dart';

PlayerViewDto _view(String hand, {bool isChopAllowed = true, int passes = 0}) =>
    PlayerViewDto(
      id: const PlayerId(0),
      hand: cards(hand),
      opponents: [
        for (var i = 1; i <= 3; i++)
          SeatedPlayer(
            id: PlayerId(i),
            seat: RelativeSeat.values[i - 1],
            isPassed: i <= passes,
            isDealer: false,
            isPicker: false,
            isGoingAlone: false,
          ),
      ],
      isMyTurnToAct: true,
      isIPicker: true,
      phase: BuryPhaseViewDto(
        isChopAllowed: isChopAllowed,
        announcedBuryCards: cards(hand).contains(card('JD'))
            ? cards('JD')
            : const [],
      ),
    );

void main() {
  final config = GameConfig.spitzer4();
  const trump = TrumpEvaluator(TrumpOrders.spitzer);
  final advisor = GuideBuryAdvisor(
    trump,
    BuryJudge(config, trump, PickCounter(config, trump)),
  );

  BuryCommandDto bury(
    String hand, {
    bool isChopAllowed = true,
    int passes = 0,
  }) =>
      advisor
              .advise(_view(hand, isChopAllowed: isChopAllowed, passes: passes))
              .command
          as BuryCommandDto;

  test('keeps every trump when there is fail to bury', () {
    final command = bury('QC 7D QS JH 9D AH KS 9C');

    expect(command.cards.any((c) => c.suit == Suit.diamonds), isFalse);
    expect(command.cards.where((c) => c.rank == Rank.queen), isEmpty);
  });

  test('leaves the fail in as few suits as possible, even over points', () {
    // K♠ and 9♣ leave only hearts; 10♥ and K♠ bank more but leave two suits.
    final command = bury('QC 7D QS JH 10H 9H KS 9C');

    expect(command.cards.toSet(), cards('KS 9C').toSet());
  });

  test('prefers burying points when it leaves the same suits', () {
    // Either pair of hearts clears hearts; the ten and king bank more.
    final command = bury('QC 7D QS JH 9D 10H KH 9S');

    expect(command.cards.toSet(), cards('10H KH').toSet());
  });

  test('buries a ten before an ace: same points, lower rank', () {
    final command = bury('QC 7D QS JH 9D JS AH 10H');

    expect(command.cards.toSet(), cards('AH 10H').toSet());
  });

  test('keeps a fail ace and buries a low card instead of its points', () {
    // Either way one fail suit is left. The A♠ can take a trick of its own;
    // the 9♣ never will.
    final command = bury('QC QH QD JS KD 9C AS 10H');

    expect(command.cards.toSet(), cards('9C 10H').toSet());
  });

  test('explains keeping the ace', () {
    final advice = advisor.advise(_view('QC QH QD JS KD 9C AS 10H'));

    expect(
      advice.reasons.join(' '),
      contains('Keep the A♠: an ace can take a trick of its own'),
    );
    expect(advice.reasons.first, contains('banks 10 points'));
  });

  test('chops when the six cards kept count 31: Q♣ 9, Q♠ 7, Q♥ 6, '
      'J♠ 5, K♦ 4, a fail nine 0', () {
    // When
    final command = bury('QC QS QH JS KD 9S 9C 9H');

    // Then
    expect(command.chop, isTrue);
  });

  test('does not chop when the six cards kept count 30', () {
    // When
    final command = bury('QC QS QH KD 9D 9S 9C 9H');

    // Then
    expect(command.chop, isFalse);
  });

  test('after picking second, chops only at 33', () {
    // Given: six cards kept that count 32, and 33
    // Then
    expect(bury('QC QS QH JS KD AS 9C 9H', passes: 1).chop, isFalse);
    expect(bury('QC QS QH QD JS 9S 9C 9H', passes: 1).chop, isTrue);
  });

  test('cannot chop when chopping is not allowed', () {
    final command = bury('QC 7D QS QH 9D JD KH 9S', isChopAllowed: false);

    expect(command.cards, isNot(contains(card('JD'))));
    expect(command.chop, isFalse);
  });

  test('explains the bury', () {
    final advice = advisor.advise(_view('QC 7D QS JH 10H 9H KS 9C'));

    expect(advice.reasons.join(' '), contains('only hearts'));
  });

  group('explaining the chop decision', () {
    List<String> reasons(String hand, {bool isChopAllowed = true}) =>
        advisor.advise(_view(hand, isChopAllowed: isChopAllowed)).reasons;

    test('says why it does not chop, with the count of the cards kept', () {
      // When
      final why = reasons('QC QS QH KD 9D 9S 9C 9H');

      // Then
      expect(
        why,
        contains(
          'No chop: the six cards you keep count 30; chop at 31 or more.',
        ),
      );
    });

    test('says why it chops, with the count of the cards kept', () {
      // When
      final why = reasons('QC QS QH JS KD 9S 9C 9H');

      // Then
      expect(
        why,
        contains(
          'Chop: the six cards you keep count 31, at least the 31 it takes to win alone, and going alone pays three times as much.',
        ),
      );
    });

    test('holding the J♦, explains that chopping is not possible', () {
      // When
      final why = reasons('QC QS JD JH AD 10D 9C 9H', isChopAllowed: false);

      // Then
      expect(why.join(' '), contains('cannot chop'));
    });
  });
}
