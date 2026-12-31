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
    summary: 'Throw',
    reasons: const ['Keep your points.'],
  );
}

/// Says each other player's chance of being the hidden partner.
class _Odds implements IPartnerReader {
  _Odds(this.bySeat);
  final Map<int, int> bySeat;
  @override
  List<PartnerEstimateDto> estimate(PlayerViewDto view) => [
    for (final MapEntry(:key, :value) in bySeat.entries)
      PartnerEstimateDto(
        playerId: PlayerId(key),
        percent: value,
        evidence: const [],
      ),
  ];
}

AdviceDto? _advise(
  PlayerViewDto view, {
  String chosen = '9S',
  Map<int, int> odds = const {},
}) => PointsToStrongFriend(
  _FakePlay(chosen),
  TableReader(_config, _values, _Odds(odds)),
  _values,
).advise(view);

Card? _played(AdviceDto? advice) => switch (advice?.command) {
  PlayCardCommandDto(:final card) => card,
  _ => null,
};

void main() {
  // The picker sits on the viewer's left and plays last. The player across
  // led a club and the friend on the right is winning it with a queen.
  PlayerViewDto view({
    String hand = 'AS 9S JD',
    String trick = '9C QS',
    int picker = 1,
    bool isAlone = true,
    bool isLeaster = false,
  }) => trickView(
    hand: hand,
    trick: trick,
    picker: picker,
    isAlone: isAlone,
    isLeaster: isLeaster,
  );

  test('a defender gives an ace to a friend winning with a queen, though the '
      'picker is still to play', () {
    // When
    final advice = _advise(view());

    // Then
    expect(_played(advice), card('AS'));
    expect(advice!.summary, 'Schmear the A♠');
    expect(advice.reasons.join(' '), contains('Q♠'));
  });

  test('a ten will do, and so will the A♦', () {
    expect(_played(_advise(view(hand: '10S 9S JD'))), card('10S'));
    expect(_played(_advise(view(hand: 'AD 8D'), chosen: '8D')), card('AD'));
  });

  test('a friend winning with only a jack is not trusted with them', () {
    expect(_played(_advise(view(trick: '9C JS'))), card('9S'));
  });

  test('nor is the picker', () {
    expect(_played(_advise(view(picker: 3))), card('9S'));
  });

  test('without an ace or ten to give, the choice stands', () {
    expect(_played(_advise(view(hand: 'KS 9S JD'))), card('9S'));
  });

  test('a choice that takes the trick stands', () {
    expect(_played(_advise(view(hand: 'AS QC'), chosen: 'QC')), card('QC'));
  });

  test('while the partner is hidden, the friend must not be the likelier '
      'partner, nor a likely one', () {
    // Given
    final hidden = view(isAlone: false);

    // Then: the friend winning is seat 3
    expect(_played(_advise(hidden, odds: {2: 50, 3: 50})), card('AS'));
    expect(_played(_advise(hidden, odds: {2: 41, 3: 60})), card('AS'));
    expect(_played(_advise(hidden, odds: {2: 40, 3: 60})), card('9S'));
    expect(_played(_advise(hidden, odds: {2: 60, 3: 70})), card('AS'));
    expect(_played(_advise(hidden, odds: {2: 60, 3: 71})), card('9S'));
  });

  test('the picker and a Leaster are left alone', () {
    expect(_played(_advise(view(picker: 0))), card('9S'));
    expect(_played(_advise(view(isLeaster: true))), card('9S'));
  });
}
