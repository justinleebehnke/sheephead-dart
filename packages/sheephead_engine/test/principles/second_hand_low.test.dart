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

/// The viewer, a defender with no clubs, follows the cards in [trick],
/// led by the player on their right: by default the picker, with the 9♦.
PlayerViewDto _view({
  String hand = 'QS 9D 8D AS',
  String trick = '9D',
  PlayerId picker = _right,
  bool isPicker = false,
  bool isLeaster = false,
}) {
  final leaders = [_right, _across];
  return PlayerViewDto(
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
          isPicker: !isPicker && !isLeaster && id == picker,
          isGoingAlone: false,
        ),
    ],
    isMyTurnToAct: true,
    phase: TrickPlayPhaseViewDto(
      trick: [
        for (final (i, c) in cards(trick).indexed)
          PlayedCardDto(playerId: leaders[i], card: c),
      ],
      legalCards: cards(hand),
    ),
  );
}

Card? _played(AdviceDto? advice) => switch (advice?.command) {
  PlayCardCommandDto(:final card) => card,
  _ => null,
};

AdviceDto? _advise(PlayerViewDto view, {String chosen = 'QS'}) =>
    SecondHandLow(_FakePlay(chosen), _reader, _values).advise(view);

void main() {
  test('a defender second to an empty trick the picker is winning plays '
      'their lowest low diamond, not a queen', () {
    // When
    final advice = _advise(_view());

    // Then
    expect(_played(advice), card('8D'));
  });

  test('nor the Q♣ or the 7♦', () {
    // When
    final advice = _advise(_view(hand: '7D 9D AS'), chosen: '7D');

    // Then
    expect(_played(advice), card('9D'));
  });

  test('says why: the queen is wasted on a trick with no points', () {
    // When
    final advice = _advise(_view());

    // Then
    expect(advice!.reasons.join(' '), contains('no points'));
  });

  test('takes a trick worth 10 or more with the queen', () {
    // When
    final advice = _advise(_view(trick: '10D'));

    // Then
    expect(_played(advice), card('QS'));
  });

  test('leaves a friend\'s trick alone', () {
    // When
    final advice = _advise(_view(picker: _left, trick: '9C'));

    // Then
    expect(_played(advice), card('QS'));
  });

  test('only plays second', () {
    // When
    final advice = _advise(_view(trick: '9D 8D', hand: 'QS KD AS'));

    // Then
    expect(_played(advice), card('QS'));
  });

  test('keeps the queen with no low diamond to play instead', () {
    // When
    final advice = _advise(_view(hand: 'QS JC AS'));

    // Then
    expect(_played(advice), card('QS'));
  });

  test('leaves any card below the queens alone', () {
    // When
    final advice = _advise(_view(hand: 'JS 9D 8D AS'), chosen: 'JS');

    // Then
    expect(_played(advice), card('JS'));
  });

  test('is for defenders, not the picker', () {
    // When
    final advice = _advise(_view(isPicker: true));

    // Then
    expect(_played(advice), card('QS'));
  });

  test('is not for a Leaster', () {
    // When
    final advice = _advise(_view(isLeaster: true));

    // Then
    expect(_played(advice), card('QS'));
  });
}
