import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

import '../support/cards.dart';

const _me = PlayerId(0);
const _left = PlayerId(1);
const _across = PlayerId(2);
const _right = PlayerId(3);

const _trump = TrumpEvaluator(TrumpOrders.spitzer);
const _values = CardValues(_trump, TrickResolver(_trump));

/// Always answers with [name], as the rest of the play rules would.
class _FakePlay implements IAdvisor {
  _FakePlay(this.name);
  final String name;

  @override
  AdviceDto advise(PlayerViewDto view) => AdviceDto(
    command: PlayCardCommandDto(playerId: _me, card: card(name)),
    summary: 'Take it',
    reasons: const ['The cheapest card that wins.'],
  );
}

/// Clubs led by the left; the viewer plays last unless [trick] is shorter.
PlayerViewDto _view({
  String hand = '9D AD 10D QS AS',
  String trick = 'AC 9C KC',
}) {
  final played = cards(trick);
  return PlayerViewDto(
    id: _me,
    hand: cards(hand),
    opponents: [
      for (final (id, seat) in [
        (_left, RelativeSeat.left),
        (_across, RelativeSeat.across),
        (_right, RelativeSeat.right),
      ])
        SeatedPlayer(
          id: id,
          seat: seat,
          isPassed: false,
          isDealer: false,
          isPicker: id == _right,
          isGoingAlone: false,
        ),
    ],
    isMyTurnToAct: true,
    phase: TrickPlayPhaseViewDto(
      trick: [
        for (final (i, c) in played.indexed)
          PlayedCardDto(playerId: [_left, _across, _right][i], card: c),
      ],
      legalCards: cards(hand),
    ),
  );
}

Card? _played(AdviceDto? advice) => switch (advice?.command) {
  PlayCardCommandDto(:final card) => card,
  _ => null,
};

AdviceDto? _advise(PlayerViewDto view, {String chosen = '9D'}) =>
    BankSurePoints(_FakePlay(chosen), _values).advise(view);

void main() {
  test('playing last with a winning card, wins with the richest one', () {
    // When
    final advice = _advise(_view());

    // Then
    expect(_played(advice), card('AD'));
  });

  test('says the trick is sure, so its points are banked', () {
    // When
    final advice = _advise(_view());

    // Then
    expect(advice!.reasons.join(' '), contains('bank'));
  });

  test('never spends a queen, jack or the 7♦ for points', () {
    // When
    final advice = _advise(_view(hand: '9D QS JC 7D AS'));

    // Then
    expect(_played(advice), card('9D'));
  });

  test('never trades a richer chosen card for a poorer one', () {
    // When
    final advice = _advise(_view(hand: '9D QS AS'), chosen: 'QS');

    // Then
    expect(_played(advice), card('QS'));
  });

  test('keeps the advice as it was when the chosen card is already the '
      'richest', () {
    // When
    final advice = _advise(_view(), chosen: 'AD');

    // Then
    expect(advice!.reasons, ['The cheapest card that wins.']);
  });

  test('waits for a sure trick: not while someone plays after', () {
    // When
    final advice = _advise(_view(trick: 'AC 9C'));

    // Then
    expect(_played(advice), card('9D'));
  });

  test('leaves a losing card alone', () {
    // When
    final advice = _advise(_view(trick: 'AC 9C QC'));

    // Then
    expect(_played(advice), card('9D'));
  });
}
