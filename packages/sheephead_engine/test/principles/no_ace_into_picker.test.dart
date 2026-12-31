import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

import '../support/cards.dart';
import '../support/trick_view.dart';

const _trump = TrumpEvaluator(TrumpOrders.spitzer);
const _values = CardValues(_trump, TrickResolver(_trump));
final _config = GameConfig.spitzer4();

class _FakePlay implements IAdvisor {
  _FakePlay(this.name);
  final String name;
  @override
  AdviceDto advise(PlayerViewDto view) => AdviceDto(
    command: PlayCardCommandDto(playerId: view.id, card: card(name)),
    summary: 'Lead',
    reasons: const ['Cash it early.'],
  );
}

AdviceDto? _advise(PlayerViewDto view, {String chosen = 'AS'}) =>
    NoAceIntoPicker(
      _FakePlay(chosen),
      TableReader(_config, _values, PartnerReader(_config, _values)),
      _values,
    ).advise(view);

Card? _played(AdviceDto? advice) => switch (advice?.command) {
  PlayCardCommandDto(:final card) => card,
  _ => null,
};

void main() {
  test('a defender on lead, the picker playing last, leads a low fail card '
      'and keeps the ace', () {
    // When: the picker is on the viewer's right
    final advice = _advise(trickView(hand: 'AS 9C JD', picker: 3));

    // Then
    expect(_played(advice), card('9C'));
    expect(advice!.summary, 'Lead the 9♣');
    expect(advice.reasons.join(' '), contains('A♠'));
  });

  test('with the picker not last, the ace is led', () {
    for (final picker in [1, 2]) {
      final view = trickView(hand: 'AS 9C JD', picker: picker);
      expect(_played(_advise(view)), card('AS'));
    }
  });

  test('a ten or king is not low: with nothing lower, the ace is led', () {
    final view = trickView(hand: 'AS KC 10H 8D', picker: 3);
    expect(_played(_advise(view)), card('AS'));
  });

  test('any other lead stands', () {
    final view = trickView(hand: 'AS KC 9H JD', picker: 3);
    expect(_played(_advise(view, chosen: 'KC')), card('KC'));
    expect(_played(_advise(view, chosen: 'JD')), card('JD'));
  });

  test('an ace played to someone else\'s lead stands', () {
    final view = trickView(hand: 'AS 9S', trick: 'KS', picker: 3);
    expect(_played(_advise(view)), card('AS'));
  });

  test('the A♦ is trump, not a fail ace', () {
    final view = trickView(hand: 'AD 9C', picker: 3);
    expect(_played(_advise(view, chosen: 'AD')), card('AD'));
  });

  test('a picker on lead and a Leaster are left alone', () {
    expect(_played(_advise(trickView(hand: 'AS 9C', picker: 0))), card('AS'));
    expect(
      _played(_advise(trickView(hand: 'AS 9C', picker: 3, isLeaster: true))),
      card('AS'),
    );
  });
}
