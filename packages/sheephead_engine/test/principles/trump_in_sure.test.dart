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
    reasons: const ['Keep the trick.'],
  );
}

/// The viewer plays third to [trick], led from across. The [picker]
/// went alone; the other two are the viewer's friends.
PlayerViewDto _view({
  String hand = 'QC JH 9D AS',
  String trick = 'AC KC',
  PlayerId picker = _left,
}) {
  final leaders = [_across, _right];
  return PlayerViewDto(
    id: _me,
    hand: cards(hand),
    isIPicker: false,
    isIGoingAlone: false,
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
          isPicker: id == picker,
          isGoingAlone: id == picker,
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

AdviceDto? _advise(PlayerViewDto view, {String chosen = 'JH'}) =>
    TrumpInSure(_FakePlay(chosen), _reader, _values).advise(view);

void main() {
  test('trumping in for a friend with a trump the enemy could still beat, '
      'a defender holding one nothing out can beat plays that instead', () {
    // Given: a friend's A♣ is winning and the picker plays after the viewer
    final view = _view();

    // When
    final advice = _advise(view);

    // Then
    expect(_played(advice), card('QC'));
    expect(advice!.reasons.join(' '), contains('no trump still out'));
  });

  test('with no trump that is sure to win, the chosen trump is played', () {
    // Given: the Q♣ is still out
    final view = _view(hand: 'JH 9D AS');

    // Then
    expect(_played(_advise(view)), card('JH'));
  });

  test('a friend already winning with a trump is left to the other rules', () {
    // Given: a friend's 10♦ is winning
    final view = _view(trick: 'AC 10D');

    // Then
    expect(_played(_advise(view)), card('JH'));
  });

  test('with only friends still to play, the chosen card is played', () {
    // Given: the picker led, a friend's A♣ is winning and only a friend plays after
    final view = _view(trick: 'KC AC', picker: _across);

    // Then
    expect(_played(_advise(view, chosen: '9D')), card('9D'));
  });
}
