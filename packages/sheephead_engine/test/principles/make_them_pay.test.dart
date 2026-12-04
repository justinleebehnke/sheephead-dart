import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_engine/src/ai/principles/make_them_pay.dart';
import 'package:test/test.dart';

import '../support/cards.dart';

const _me = PlayerId(0);
const _left = PlayerId(1);
const _across = PlayerId(2);
const _right = PlayerId(3);

/// Always answers with [card], as the rest of the play rules would.
class _FakePlay implements IAdvisor {
  _FakePlay(this.name);
  final String name;

  @override
  AdviceDto advise(PlayerViewDto view) => AdviceDto(
    command: PlayCardCommandDto(playerId: _me, card: card(name)),
    summary: 'Win it cheaply',
    reasons: const ['The cheapest card that wins.'],
  );
}

SeatedPlayer _seat(PlayerId id, RelativeSeat seat) => SeatedPlayer(
  id: id,
  seat: seat,
  isPassed: false,
  isDealer: false,
  isPicker: false,
  isGoingAlone: false,
);

/// Hearts led by across, followed by right; the left plays after me. On an
/// earlier hearts trick the left [leftShowedOut] or followed suit.
PlayerViewDto _view({required bool leftShowedOut, String trick = 'AH KH'}) {
  final played = cards(trick);
  return PlayerViewDto(
    id: _me,
    hand: cards('JC QH 9D KS'),
    opponents: [
      _seat(_left, RelativeSeat.left),
      _seat(_across, RelativeSeat.across),
      _seat(_right, RelativeSeat.right),
    ],
    isMyTurnToAct: true,
    isIPicker: true,
    phase: TrickPlayPhaseViewDto(
      leadSuit: Suit.hearts,
      trick: [
        PlayedCardDto(playerId: _across, card: played[0]),
        PlayedCardDto(playerId: _right, card: played[1]),
      ],
      legalCards: cards('JC QH 9D KS'),
      history: [
        TakenTrickDto(
          plays: [
            PlayedCardDto(playerId: _right, card: card('10H')),
            PlayedCardDto(playerId: _me, card: card('AD')),
            PlayedCardDto(
              playerId: _left,
              card: card(leftShowedOut ? '9C' : '9H'),
            ),
            PlayedCardDto(playerId: _across, card: card('KC')),
          ],
          winnerId: _me,
          points: 25,
        ),
      ],
    ),
  );
}

void main() {
  final config = GameConfig.spitzer4();
  final advisor = MakeThemPay(
    _FakePlay('9D'),
    TrumpEvaluator(config.trumpOrder),
  );

  Card played(PlayerViewDto view) =>
      (advisor.advise(view)!.command as PlayCardCommandDto).card;

  test('trumps with a jack, not a low diamond, when a player behind has '
      'shown out of the suit', () {
    // Given
    final view = _view(leftShowedOut: true);

    // When
    final chosen = played(view);

    // Then
    expect(chosen, card('JC'));
  });

  test('says why: make them pay for it', () {
    // Given
    final view = _view(leftShowedOut: true);

    // When
    final advice = advisor.advise(view)!;

    // Then
    expect(advice.summary, 'Make them pay: trump with the J♣');
    expect(
      advice.reasons.join(' '),
      contains('The player on your left showed out of hearts'),
    );
  });

  test('keeps the low trump when nobody behind has shown out', () {
    // Given
    final view = _view(leftShowedOut: false);

    // When
    final chosen = played(view);

    // Then
    expect(chosen, card('9D'));
  });

  test('keeps the low trump once the trick is already trumped', () {
    // Given
    final view = _view(leftShowedOut: true, trick: 'AH 8D');

    // When
    final chosen = played(view);

    // Then
    expect(chosen, card('9D'));
  });

  for (final (what, name) in [
    ('throws off a fail card', 'KS'),
    ('already trumps with a queen', 'QH'),
  ]) {
    test('leaves the card alone when the play $what', () {
      // Given
      final view = _view(leftShowedOut: true);
      final other = MakeThemPay(
        _FakePlay(name),
        TrumpEvaluator(config.trumpOrder),
      );

      // When
      final chosen = (other.advise(view)!.command as PlayCardCommandDto).card;

      // Then
      expect(chosen, card(name));
    });
  }
}
