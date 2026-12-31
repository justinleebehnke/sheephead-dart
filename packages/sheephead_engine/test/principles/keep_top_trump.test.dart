import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

import '../support/cards.dart';
import '../support/trick_view.dart';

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
    summary: 'Schmear',
    reasons: const ['Get points home.'],
  );
}

/// The viewer plays last to [trick], led by the picker on their right, who
/// went alone; the other two are the viewer's friends.
PlayerViewDto _view({
  String hand = 'QC JC 8D',
  String trick = '9D AC 7D',
  bool isPicker = false,
}) {
  final leaders = [_right, _across, _left];
  return PlayerViewDto(
    id: _me,
    hand: cards(hand),
    isIPicker: isPicker,
    isIGoingAlone: isPicker,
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
          isPicker: !isPicker && id == _right,
          isGoingAlone: !isPicker && id == _right,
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

AdviceDto? _advise(PlayerViewDto view, {String chosen = 'QC'}) =>
    KeepTopTrump(_FakePlay(chosen), _reader, _values).advise(view);

void main() {
  test('a defender about to schmear the Q♣ onto a trick their friend has '
      'for sure gives the richest lower card instead', () {
    // Given: a friend's 7♦ is winning, and the viewer plays last
    final view = _view();

    // When
    final advice = _advise(view);

    // Then
    expect(_played(advice), card('JC'));
    expect(advice!.reasons.join(' '), contains('Q♣'));
  });

  test('nor onto a friend\'s winner that only friends could still beat', () {
    // Given: the picker led and a friend's J♠ beat it; a friend plays last
    final view = _view(trick: 'JD JS', hand: 'QC 9D');

    // When
    final advice = _advise(view);

    // Then
    expect(_played(advice), card('9D'));
    expect(advice!.reasons.join(' '), contains('only friends'));
  });

  test('nor, playing last, onto a friend\'s winning fail card', () {
    // Given: the picker led a heart and a friend's A♥ is winning
    final view = _view(trick: 'KH AH 9H', hand: 'QS 9S');

    // Then
    expect(_played(_advise(view, chosen: 'QS')), card('9S'));
  });

  test('with an enemy still to play who could beat it, the queen is '
      'played', () {
    // Given: a friend across led the J♠; the picker, on the left, plays last
    final view = trickView(
      hand: 'QC 9D',
      trick: 'JS 8D',
      picker: 1,
      isAlone: true,
    );

    // Then
    expect(_played(_advise(view)), card('QC'));
  });

  test('with nothing below the queens to play, the queen is played', () {
    // Given
    final view = _view(hand: 'QC QS');

    // Then
    expect(_played(_advise(view)), card('QC'));
  });

  test('a lower card already chosen is left alone', () {
    // Given
    final view = _view();

    // Then
    expect(_played(_advise(view, chosen: '8D')), card('8D'));
  });

  test('while the picker is winning, the queen is played', () {
    // Given: the picker's Q♠ is winning
    final view = _view(trick: 'QS AC 9D');

    // Then
    expect(_played(_advise(view)), card('QC'));
  });

  test('a picker is not held back', () {
    // Given: the viewer is the picker, playing last
    final view = _view(isPicker: true);

    // Then
    expect(_played(_advise(view)), card('QC'));
  });
}
