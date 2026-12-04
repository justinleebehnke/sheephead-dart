import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

import '../support/cards.dart';

PlayerViewDto _view(String hand, {bool isChopAllowed = true}) => PlayerViewDto(
  id: const PlayerId(1),
  hand: cards(hand),
  opponents: const [],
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
  final advisor = GuideBuryAdvisor(
    config,
    const TrumpEvaluator(TrumpOrders.spitzer),
    HandEvaluator(config),
    chopStrength: 99,
  );

  BuryCommandDto bury(String hand, {bool isChopAllowed = true}) =>
      advisor.advise(_view(hand, isChopAllowed: isChopAllowed)).command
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

  test('chops with four sure tricks', () {
    final command = bury('QC 7D QS QH 9D JS KH 9S');

    expect(command.chop, isTrue);
  });

  test('does not chop with three sure tricks', () {
    final command = bury('QC 7D QS JH 9D JS KH 9S');

    expect(command.chop, isFalse);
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
    final standard = GuideBuryAdvisor(
      config,
      const TrumpEvaluator(TrumpOrders.spitzer),
      HandEvaluator(config),
    );

    List<String> reasons(String hand, {bool isChopAllowed = true}) =>
        standard.advise(_view(hand, isChopAllowed: isChopAllowed)).reasons;

    test('says why it does not chop, with the hand\'s strength', () {
      // Given: the A♠ is kept and the nines buried, so the kept Q♣ Q♥ J♠
      // 9♦ 8♦ A♠ score 3+3+2+1+1+1 = 11.
      final why = reasons('QC QH JS 9D 8D AS 9C 9H').last;

      // Then
      expect(why, contains('No chop'));
      expect(why, contains('strength of 11'));
      expect(why, contains('12'));
      expect(why, contains('4 sure tricks'));
    });

    test('says why it chops on strength', () {
      // Given: kept Q♣ Q♠ J♣ J♥ A♦ 10♦ = 3+3+2+2+1+1 = 12.
      final why = reasons('QC QS JC JH AD 10D 9C 9H').last;

      // Then
      expect(why, contains('strength of 12'));
    });

    test('holding the J♦, explains that chopping is not possible', () {
      // When
      final why = reasons('QC QS JD JH AD 10D 9C 9H', isChopAllowed: false);

      // Then
      expect(why.join(' '), contains('cannot chop'));
    });
  });
}
