import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

import '../support/cards.dart';

const _me = PlayerId(0);
const _trump = TrumpEvaluator(TrumpOrders.spitzer);
const _values = CardValues(_trump, TrickResolver(_trump));
const _equal = EqualCards(_values, Card(Suit.diamonds, Rank.jack));

/// The viewer holds [hand], all legal, with [played] taken in an earlier
/// trick and [trick] on the table.
PlayerViewDto _view(String hand, {String played = '', String trick = ''}) =>
    PlayerViewDto(
      id: _me,
      hand: cards(hand),
      opponents: const [],
      isMyTurnToAct: true,
      phase: TrickPlayPhaseViewDto(
        trick: [
          if (trick.isNotEmpty)
            for (final (i, c) in cards(trick).indexed)
              PlayedCardDto(playerId: PlayerId(3 - i), card: c),
        ],
        legalCards: cards(hand),
        history: [
          if (played.isNotEmpty)
            TakenTrickDto(
              plays: [
                for (final (i, c) in cards(played).indexed)
                  PlayedCardDto(playerId: PlayerId(i), card: c),
              ],
              winnerId: _me,
              points: 0,
            ),
        ],
      ),
    );

void main() {
  test('a trump with no equal in hand stands alone', () {
    // When
    final equal = _equal.equalTo(card('QS'), _view('QS 8D AS'));

    // Then
    expect(equal, [card('QS')]);
  });

  test('the top three trump are equal on lead, whatever their points', () {
    // When
    final equal = _equal.equalTo(card('QC'), _view('QC 7D QS AS'));

    // Then
    expect(equal, cards('QC 7D QS'));
  });

  test('trump with an unseen card ranked between them are not equal', () {
    // When
    final equal = _equal.equalTo(card('QS'), _view('QS QD AS'));

    // Then
    expect(equal, [card('QS')]);
  });

  test('a card played earlier no longer separates two trump', () {
    // When
    final equal = _equal.equalTo(card('QS'), _view('QS QD AS', played: 'QH'));

    // Then
    expect(equal, cards('QS QD'));
  });

  test('trump that might lose the trick must be worth the same points', () {
    // When
    final equal = _equal.equalTo(card('AD'), _view('AD 10D 9S'));

    // Then
    expect(equal, [card('AD')]);
  });

  test('cards that might lose but are worth the same points are equal', () {
    // When
    final equal = _equal.equalTo(card('JS'), _view('JS JH 9S'));

    // Then
    expect(equal, cards('JS JH'));
  });

  test('a higher card already in the trick means points matter', () {
    // When
    final equal = _equal.equalTo(card('7D'), _view('7D QS AS', trick: 'QC'));

    // Then
    expect(equal, [card('7D')]);
  });

  test('the hidden J♦ is never called equal: playing it tells the table', () {
    // When
    final equal = _equal.equalTo(card('JH'), _view('JH JD 9S'));

    // Then
    expect(equal, [card('JH')]);
  });

  test('a fail card is left to the principles that name fail cards', () {
    // When
    final equal = _equal.equalTo(card('AS'), _view('AS AH QC'));

    // Then
    expect(equal, [card('AS')]);
  });
}
