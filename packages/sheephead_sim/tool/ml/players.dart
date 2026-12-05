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
/// A `+last` suffix makes it always pick when everyone before it passed.
ISheepheadAi makeAi(String spec, int seed) {
  final doubt = RegExp(r'^v6\+doubt(\d+)$').firstMatch(spec);
  if (doubt != null) return _doubting(seed, int.parse(doubt.group(1)!));
  final ace = RegExp(r'\+ace(\d+)$').firstMatch(spec);
  if (ace != null) {
    return _BuryOverride(
      makeAi(spec.substring(0, ace.start), seed),
      aceKeepWorth: int.parse(ace.group(1)!),
    );
  }
  for (final (suffix, wrap) in <(String, ISheepheadAi Function(ISheepheadAi))>[
    ('+void', (ai) => _BuryOverride(ai, aceKeepWorth: 15)),
    ('+chop11', (ai) => _BuryOverride(ai, chopCounts: const [31, 32, 31, 31])),
    ('+third9', _ThirdSeatJack.new),
    ('+payvoid', (ai) => _MakeThemPay(ai, pickerOnly: false, onlyVoid: true)),
    ('+payrich', (ai) => _MakeThemPay(ai, pickerOnly: false, richAt: 15)),
    ('+payall', (ai) => _MakeThemPay(ai, pickerOnly: false)),
    ('+pay', (ai) => _MakeThemPay(ai, pickerOnly: true)),
  ]) {
    if (spec.endsWith(suffix)) {
      return wrap(makeAi(spec.substring(0, spec.length - suffix.length), seed));
    }
  }
  if (spec.endsWith('+last')) {
    return _LastPicks(makeAi(spec.substring(0, spec.length - 5), seed));
  }
  final base = const AiFactory().createAi(AiKind.rules, config, seed: seed);
  if (spec == 'v6') return base;
  final play = policy(spec, seed);
  return PlayOverrideAi(
    base,
    (v) => PlayCardCommandDto(playerId: v.id, card: play(v)),
  );
}

/// Picks whenever it is the last who may: everyone before it passed.
class _LastPicks implements ISheepheadAi {
  _LastPicks(this._inner);
  final ISheepheadAi _inner;

  @override
  CommandDto decidePick(PlayerViewDto v) => v.opponents.every((o) => o.isPassed)
      ? PickCommandDto(v.id)
      : _inner.decidePick(v);
  @override
  CommandDto decideBury(PlayerViewDto v) => _inner.decideBury(v);
  @override
  CommandDto declareSteal(PlayerViewDto v) => _inner.declareSteal(v);
  @override
  CommandDto decidePlay(PlayerViewDto v) => _inner.decidePlay(v);
}

/// v11's bury and chop rule with one setting changed.
class _BuryOverride implements ISheepheadAi {
  _BuryOverride(
    this._inner, {
    int aceKeepWorth = 12,
    List<int> chopCounts = const [32, 33, 32, 32],
  }) : _bury = GuideBuryAdvisor(
         TrumpEvaluator(config.trumpOrder),
         BuryJudge(
           config,
           TrumpEvaluator(config.trumpOrder),
           PickCounter(config, TrumpEvaluator(config.trumpOrder)),
           chopCounts: chopCounts,
           aceKeepWorth: aceKeepWorth,
         ),
       );
  final ISheepheadAi _inner;
  final GuideBuryAdvisor _bury;

  @override
  CommandDto decidePick(PlayerViewDto v) => _inner.decidePick(v);
  @override
  CommandDto decideBury(PlayerViewDto v) => _bury.advise(v).command;
  @override
  CommandDto declareSteal(PlayerViewDto v) => _inner.declareSteal(v);
  @override
  CommandDto decidePlay(PlayerViewDto v) => _inner.decidePlay(v);
}

/// The third seat holding the J♦ picks from strength 9, as the dealer does.
class _ThirdSeatJack implements ISheepheadAi {
  _ThirdSeatJack(this._inner);
  final ISheepheadAi _inner;
  static final _hands = HandEvaluator(config);

  @override
  CommandDto decidePick(PlayerViewDto v) {
    final isThird = v.opponents.where((o) => o.isPassed).length == 2;
    if (isThird &&
        v.hand.contains(config.partnerCard) &&
        _hands.strength(v.hand) >= 9) {
      return PickCommandDto(v.id);
    }
    return _inner.decidePick(v);
  }

  @override
  CommandDto decideBury(PlayerViewDto v) => _inner.decideBury(v);
  @override
  CommandDto declareSteal(PlayerViewDto v) => _inner.declareSteal(v);
  @override
  CommandDto decidePlay(PlayerViewDto v) => _inner.decidePlay(v);
}

/// "Make them pay for it": trumping a fail trick with someone still to play,
/// never trump with a low diamond; use at least a jack (the weakest such),
/// so an overtrump costs them a queen or better.
class _MakeThemPay implements ISheepheadAi {
  _MakeThemPay(
    this._inner, {
    required this.pickerOnly,
    this.onlyVoid = false,
    this.richAt = 0,
  });
  final ISheepheadAi _inner;
  final bool pickerOnly;

  /// Only when a player still to play has shown out of the led suit.
  final bool onlyVoid;

  /// Only when the cards already in the trick are worth this much.
  final int richAt;
  static final _trump = TrumpEvaluator(config.trumpOrder);
  static final _lowestJack = config.trumpOrder.lastIndexWhere(
    (c) => c.rank == Rank.jack,
  );

  @override
  CommandDto decidePlay(PlayerViewDto v) {
    final chosen = _inner.decidePlay(v);
    if (pickerOnly && !v.isIPicker) return chosen;
    if (chosen is! PlayCardCommandDto) return chosen;
    final phase = v.phase as TrickPlayPhaseViewDto;
    final trick = phase.trick;
    if (trick.isEmpty || trick.length == 3) return chosen;
    if (_trump.isTrump(trick.first.card)) return chosen;
    if (trick.any((p) => _trump.isTrump(p.card))) return chosen;
    final points = trick.fold<int>(0, (s, p) => s + _trump.cardPoints(p.card));
    if (points < richAt) return chosen;
    if (onlyVoid && !_voidBehind(v, phase)) return chosen;
    final order = config.trumpOrder;
    if (!_trump.isTrump(chosen.card) ||
        order.indexOf(chosen.card) <= _lowestJack) {
      return chosen;
    }
    final high = [
      for (final c in phase.legalCards)
        if (_trump.isTrump(c) && order.indexOf(c) <= _lowestJack) c,
    ];
    if (high.isEmpty) return chosen;
    high.sort((a, b) => order.indexOf(b).compareTo(order.indexOf(a)));
    return PlayCardCommandDto(playerId: v.id, card: high.first);
  }

  @override
  CommandDto decidePick(PlayerViewDto v) => _inner.decidePick(v);
  @override
  CommandDto decideBury(PlayerViewDto v) => _inner.decideBury(v);
  @override
  CommandDto declareSteal(PlayerViewDto v) => _inner.declareSteal(v);

  /// Someone still to play this trick failed to follow the led fail suit
  /// on an earlier trick, so they can trump it.
  bool _voidBehind(PlayerViewDto v, TrickPlayPhaseViewDto phase) {
    final lead = phase.trick.first.card;
    bool ofSuit(Card c) => !_trump.isTrump(c) && c.suit == lead.suit;
    final played = {v.id, for (final p in phase.trick) p.playerId};
    final behind = [
      for (final o in v.opponents)
        if (!played.contains(o.id)) o.id,
    ];
    for (final t in phase.history) {
      final first = t.plays.first.card;
      if (!ofSuit(first)) continue;
      for (final p in t.plays.skip(1)) {
        if (behind.contains(p.playerId) && !ofSuit(p.card)) return true;
      }
    }
    return false;
  }
}

/// Today's rules AI (v9), but a defender schmears only to a friend at most
/// [limit] percent likely to be the hidden partner. The principle list is
/// AiFactory's, copied: `v6+doubt100` is the control.
ISheepheadAi _doubting(int seed, int limit) {
  final base = const AiFactory().createAi(AiKind.rules, config, seed: seed);
  final trump = TrumpEvaluator(config.trumpOrder);
  final values = CardValues(trump, TrickResolver(trump));
  final names = CardNames(values);
  final play = MakeThemPay(
    PrincipledPlayAdvisor(
      TableReader(config, values, PartnerReader(config, values)),
      [
        const OnlyCard(),
        LeasterPlay(values),
        PickerCashesAcesWhenEnemiesOut(values),
        PickerCashesBoss(values),
        PickerLeadsJack(values),
        PickerLeadsHighTrump(values),
        PartnerLeadsTrump(values),
        LeadFriendsThrow(values),
        DefenderLeadsLateTrump(values),
        LeadAceIntoBarePicker(values),
        LeadFailAce(values),
        DefenderLeadsFail(values, names),
        DefenderLeadsTrump(values),
        LeadCheapest(values, names),
        SafeSchmear(
          values,
          names,
          isTrumpCounted: true,
          partnerDoubtLimit: limit,
        ),
        TrumpInForFriend(values),
        CoverFriend(values, isTrumpCounted: true),
        GiveLittleToFriend(values, names),
        DefenderTrumpsHigh(values),
        WinCheaply(values),
        ShedFewestTrumpPoints(values),
        ThrowCheapest(values, names, isStopperKept: true),
      ],
    ),
    trump,
  );
  return PlayOverrideAi(base, (v) => play.advise(v)!.command);
}
