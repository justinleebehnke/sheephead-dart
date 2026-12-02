// Scratch: named card-play policies for duels, panels and look-ahead
// playouts. Picking, burying and stealing are always v6's.
//   v6        the shipped principled AI
//   v6nt      v6 that never trusts a partner read short of certainty
//   v6t70     v6 that trusts a partner read at 70%
//   v6lowlead v6 without the picker's high-trump and boss-cashing leads
//   noisy     v6 that plays a random legal card 15% of the time
//   net:PATH  the learned network in PATH
import 'dart:math';

import 'package:sheephead_engine/sheephead_engine.dart';

import 'ml_common.dart';

typedef CardChoice = Card Function(PlayerViewDto view);

final _trump = TrumpEvaluator(config.trumpOrder);
final _values = CardValues(_trump, TrickResolver(_trump));
final _netCache = <String, Mlp>{};

/// The reader before the chop fix: against a lone picker, it still took
/// the J♦ player for the partner.
class _BuggyReader implements ITableReader {
  _BuggyReader(this._inner);
  final ITableReader _inner;
  @override
  TableReadDto read(PlayerViewDto view, TrickPlayPhaseViewDto phase) {
    final r = _inner.read(view, phase);
    final jd = [
      for (final t in phase.history) ...t.plays,
      ...phase.trick,
    ].where((p) => p.card == const Card(Suit.diamonds, Rank.jack)).firstOrNull;
    if (!r.isGoingAlone || jd == null) return r;
    return TableReadDto(
      playerId: r.playerId,
      hand: r.hand,
      legalCards: r.legalCards,
      trick: r.trick,
      isLeaster: r.isLeaster,
      role: r.role,
      isGoingAlone: r.isGoingAlone,
      isPartnerRevealed: true,
      friends: [
        for (final f in r.friends)
          if (f != jd.playerId) f,
      ],
      playersAfter: r.playersAfter,
      isPickerLast: r.isPickerLast,
      outstandingTrump: r.outstandingTrump,
      bossTrump: r.bossTrump,
      ledSuits: r.ledSuits,
      pickerVoidSuits: r.pickerVoidSuits,
      winning: r.winning,
      trickPoints: r.trickPoints,
      winningCards: r.winningCards,
      isWinnerUnbeatable: r.isWinnerUnbeatable,
    );
  }
}

IAdvisor _principled({
  int trust = 90,
  bool highLeads = true,
  bool bug = false,
  String v7 = '',
}) => PrincipledPlayAdvisor(
  () {
    final ITableReader r = TableReader(
      config,
      _values,
      PartnerReader(config, _values),
      partnerOddsToTrust: trust,
    );
    final hidden = v7.contains('H')
        ? HiddenPartnerCardReader(r, config.partnerCard)
        : r;
    return bug ? _BuggyReader(hidden) : hidden;
  }(),
  [
    const OnlyCard(),
    LeasterPlay(_values),
    if (v7.contains('V')) PickerCashesAcesWhenEnemiesOut(_values),
    if (v7.contains('P')) PickerLeadsLoser(_values),
    if (highLeads) PickerCashesBoss(_values),
    if (v7.contains('A'))
      PickerLeadsJack(
        _values,
        isLowestTrumpLed: v7.contains('L'),
        keptPartnerCard: v7.contains('K')
            ? const Card(Suit.diamonds, Rank.jack)
            : null,
      ),
    if (highLeads) PickerLeadsHighTrump(_values),
    PartnerLeadsTrump(_values),
    if (v7.contains('F')) LeadFriendsThrow(_values),
    if (v7.contains('O')) DefenderLeadsLateTrump(_values),
    if (v7.contains('X')) LeadAceIntoBarePicker(_values),
    LeadFailAce(_values),
    DefenderLeadsFail(
      _values,
      CardNames(_values, isShortSuitPreferred: v7.contains('E')),
      isLowestLed: v7.contains('W'),
    ),
    DefenderLeadsTrump(_values),
    LeadCheapest(
      _values,
      CardNames(_values, isShortSuitPreferred: v7.contains('E')),
    ),
    SafeSchmear(
      _values,
      CardNames(_values, isShortSuitPreferred: v7.contains('E')),
      isTenFirst: v7.contains('T'),
      isTrumpCounted: v7.contains('Z'),
    ),
    if (v7.contains('B')) TrumpInForFriend(_values),
    CoverFriend(
      _values,
      isFailLeadOnly: v7.contains('N'),
      isTrumpCounted: v7.contains('Y'),
    ),
    GiveLittleToFriend(
      _values,
      CardNames(_values, isShortSuitPreferred: v7.contains('E')),
    ),
    if (v7.contains('D')) PickerTrumpsWithJack(_values),
    if (v7.contains('M')) PickerLetsLowTrickGo(_values),
    if (v7.contains('G')) DefenderTrumpsHigh(_values),
    WinCheaply(_values),
    if (v7.contains('C'))
      ShedFewestTrumpPoints(_values)
    else
      KeepHighTrump(_values),
    ThrowCheapest(
      _values,
      CardNames(_values, isShortSuitPreferred: v7.contains('E')),
      isStopperKept: v7.contains('S'),
    ),
  ],
);

CardChoice _fromAdvisor(IAdvisor a) =>
    (v) => (a.advise(v)!.command as PlayCardCommandDto).card;

CardChoice _fromNet(Mlp net) {
  final reader = tableReader();
  return (v) {
    final p = v.phase as TrickPlayPhaseViewDto;
    if (p.legalCards.length == 1) return p.legalCards.single;
    final f = encode(v, p, reader.read(v, p));
    final q = [for (final x in f) (x.clamp(0, 1) * 255).round() / 255];
    final out = net.forward(q);
    var best = p.legalCards.first;
    for (final c in p.legalCards) {
      if (out[cardIndex[c]!] > out[cardIndex[best]!]) best = c;
    }
    return best;
  };
}

/// The card-play policy named [spec]; [seed] drives any randomness.
CardChoice policy(String spec, int seed) {
  if (spec.startsWith('net:')) {
    final path = spec.substring(4);
    return _fromNet(_netCache.putIfAbsent(path, () => Mlp.load(path)));
  }
  if (spec.startsWith('v7:')) {
    return _fromAdvisor(_principled(v7: spec.substring(3)));
  }
  switch (spec) {
    case 'v6':
      return _fromAdvisor(_principled());
    case 'v6bug':
      return _fromAdvisor(_principled(bug: true));
    case 'v6fix':
      return _fromAdvisor(_principled());
    case 'v6nt':
      return _fromAdvisor(_principled(trust: 101));
    case 'v6t70':
      return _fromAdvisor(_principled(trust: 70));
    case 'v6lowlead':
      return _fromAdvisor(_principled(highLeads: false));
    case 'noisy':
      final base = _fromAdvisor(_principled());
      final rnd = Random(seed);
      return (v) {
        final legal = (v.phase as TrickPlayPhaseViewDto).legalCards;
        return rnd.nextDouble() < 0.15
            ? legal[rnd.nextInt(legal.length)]
            : base(v);
      };
  }
  throw ArgumentError('unknown player $spec');
}

/// A whole AI: v6 for picking, burying and stealing, [spec] for card play.
ISheepheadAi makeAi(String spec, int seed) {
  final base = const AiFactory().createAi(AiKind.rules, config, seed: seed);
  if (spec == 'v6') return base;
  final play = policy(spec, seed);
  return PlayOverrideAi(
    base,
    (v) => PlayCardCommandDto(playerId: v.id, card: play(v)),
  );
}
