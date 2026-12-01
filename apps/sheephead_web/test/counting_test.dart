import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_web/src/counting.dart';

const _qc = Card(Suit.clubs, Rank.queen);
const _ah = Card(Suit.hearts, Rank.ace);
const _jd = Card(Suit.diamonds, Rank.jack);
const _nineS = Card(Suit.spades, Rank.nine);
const _tenH = Card(Suit.hearts, Rank.ten);

PlayerViewDto _view(PhaseViewDto phase) => PlayerViewDto(
  id: const PlayerId(0),
  hand: const [],
  opponents: const [],
  isMyTurnToAct: true,
  phase: phase,
);

const _phase = TrickPlayPhaseViewDto(
  history: [
    TakenTrickDto(
      plays: [
        PlayedCardDto(playerId: PlayerId(0), card: _qc),
        PlayedCardDto(playerId: PlayerId(1), card: _ah),
        PlayedCardDto(playerId: PlayerId(2), card: _jd),
        PlayedCardDto(playerId: PlayerId(3), card: _nineS),
      ],
      winnerId: PlayerId(0),
      points: 16,
    ),
  ],
  trick: [PlayedCardDto(playerId: PlayerId(1), card: _tenH)],
);

void main() {
  test('the cards played this hand include the trick on the table', () {
    expect(playedCards(_view(_phase)), {_qc, _ah, _jd, _nineS, _tenH});
  });

  test('counts the trump played so far', () {
    expect(trumpPlayed(_view(_phase)), 2);
  });

  test('adds up the card points each player has taken this hand', () {
    expect(handPoints(_view(_phase)), {const PlayerId(0): 16});
  });

  test('outside trick play there is nothing to count', () {
    final view = _view(const PickPhaseViewDto());
    expect(playedCards(view), isNull);
    expect(trumpPlayed(view), isNull);
    expect(handPoints(view), isNull);
  });
}
