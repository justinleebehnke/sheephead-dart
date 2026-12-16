import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

import '../support/cards.dart';

const _me = PlayerId(0);
const _left = PlayerId(1);
const _across = PlayerId(2);
const _right = PlayerId(3);

const _trump = TrumpEvaluator(TrumpOrders.spitzer);
const _values = CardValues(_trump, TrickResolver(_trump));
final _config = GameConfig.spitzer4();
final _reader = TableReader(_config, _values, PartnerReader(_config, _values));

/// Always answers with [name], as the rest of the play rules would.
class _FakePlay implements IAdvisor {
  _FakePlay(this.name);
  final String name;

  @override
  AdviceDto advise(PlayerViewDto view) => AdviceDto(
    command: PlayCardCommandDto(playerId: _me, card: card(name)),
    summary: 'Trump in',
    reasons: const ['Take the trick.'],
  );
}

/// The viewer, the picker with no clubs, follows the card in [trick], led
/// by the defender on their right: by default the A♣ (11 points).
PlayerViewDto _view({
  String hand = 'AD QH QS 9D AS',
  String trick = 'AC',
  bool isPicker = true,
  bool isLeaster = false,

  /// The right showed the J♦ in an earlier trick.
  bool isRightPartner = false,
}) => PlayerViewDto(
  id: _me,
  hand: cards(hand),
  isIPicker: isPicker,
  isLeaster: isLeaster,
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
        isPicker: !isPicker && !isLeaster && id == _left,
        isGoingAlone: false,
      ),
  ],
  isMyTurnToAct: true,
  phase: TrickPlayPhaseViewDto(
    trick: [
      for (final (i, c) in cards(trick).indexed)
        PlayedCardDto(playerId: [_right, _across][i], card: c),
    ],
    legalCards: cards(hand),
    history: [
      if (isRightPartner)
        TakenTrickDto(
          plays: [
            PlayedCardDto(playerId: _left, card: card('9H')),
            PlayedCardDto(playerId: _across, card: card('KH')),
            PlayedCardDto(playerId: _right, card: card('JD')),
            PlayedCardDto(playerId: _me, card: card('8D')),
          ],
          winnerId: _right,
          points: 6,
        ),
    ],
  ),
);

Card? _played(AdviceDto? advice) => switch (advice?.command) {
  PlayCardCommandDto(:final card) => card,
  _ => null,
};

AdviceDto? _advise(PlayerViewDto view, {String chosen = 'AD'}) =>
    PickerSecondQueen(_FakePlay(chosen), _reader, _values).advise(view);

void main() {
  test('the picker second to a rich trick takes it with their lowest queen, '
      'not the A♦', () {
    // When
    final advice = _advise(_view());

    // Then
    expect(_played(advice), card('QH'));
  });

  test('nor the 10♦', () {
    // When
    final advice = _advise(_view(hand: '10D QS 9D AS'), chosen: '10D');

    // Then
    expect(_played(advice), card('QS'));
  });

  test('says why: two players still to play could take the points back', () {
    // When
    final advice = _advise(_view());

    // Then
    expect(advice!.reasons.join(' '), contains('overtrump'));
  });

  test('takes a trick worth under 10 with the A♦ as chosen', () {
    // When
    final advice = _advise(_view(trick: 'KC'));

    // Then
    expect(_played(advice), card('AD'));
  });

  test('keeps the A♦ with no queen to take it', () {
    // When
    final advice = _advise(_view(hand: 'AD JC 9D AS'));

    // Then
    expect(_played(advice), card('AD'));
  });

  test('leaves a trick the partner is winning alone', () {
    // When
    final advice = _advise(_view(isRightPartner: true));

    // Then
    expect(_played(advice), card('AD'));
  });

  test('only plays second', () {
    // When
    final advice = _advise(_view(trick: 'AC 9C'));

    // Then
    expect(_played(advice), card('AD'));
  });

  test('leaves any other chosen card alone', () {
    // When
    final advice = _advise(_view(), chosen: '9D');

    // Then
    expect(_played(advice), card('9D'));
  });

  test('is for the picker, not a defender', () {
    // When
    final advice = _advise(_view(isPicker: false));

    // Then
    expect(_played(advice), card('AD'));
  });

  test('is not for a Leaster', () {
    // When
    final advice = _advise(_view(isPicker: false, isLeaster: true));

    // Then
    expect(_played(advice), card('AD'));
  });
}
