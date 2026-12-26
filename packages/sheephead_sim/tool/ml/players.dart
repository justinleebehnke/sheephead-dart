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
  // Any whole-AI spec (e.g. `cur`): its card play.
  final ai = makeAi(spec, seed);
  return (v) => (ai.decidePlay(v) as PlayCardCommandDto).card;
}

/// A whole AI: v6 for picking, burying and stealing, [spec] for card play.
/// A `+last` suffix makes it always pick when everyone before it passed.
ISheepheadAi makeAi(String spec, int seed) {
  if (spec.endsWith('+noisy')) {
    final inner = makeAi(spec.substring(0, spec.length - 6), seed);
    final rnd = Random(seed);
    return PlayOverrideAi(inner, (v) {
      final legal = (v.phase as TrickPlayPhaseViewDto).legalCards;
      return rnd.nextDouble() < 0.15
          ? PlayCardCommandDto(
              playerId: v.id,
              card: legal[rnd.nextInt(legal.length)],
            )
          : inner.decidePlay(v);
    });
  }
  final cur = RegExp(
    r'^cur(@\d+)?((?:-take|-keep|-bank|-second|-pickq|-keepq|-trumpsure)*)$',
  ).firstMatch(spec);
  if (cur != null) {
    final off = cur.group(2)!;
    return _current(
      seed,
      trust: int.parse(cur.group(1)?.substring(1) ?? '90'),
      isTakeOn: !off.contains('-take'),
      isKeepOn: !off.contains('-keep'),
      isBankOn: !off.contains('-bank'),
      isSecondOn: !off.contains('-second'),
      isPickqOn: !off.contains('-pickq'),
      isKeepqOn: !off.contains('-keepq'),
      isTrumpsureOn: !off.contains('-trumpsure'),
    );
  }
  if (spec == 'beginner') {
    return PlayOverrideAi(
      const AiFactory().createAi(AiKind.rules, config, seed: seed),
      _beginnerPlay,
    );
  }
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
    ('+chop11', (ai) => _BuryOverride(ai, chopCounts: const [30, 32, 31, 30])),
    ('+third9', _ThirdSeatJack.new),
    ('+payvoid', (ai) => _MakeThemPay(ai, pickerOnly: false, onlyVoid: true)),
    ('+payrich', (ai) => _MakeThemPay(ai, pickerOnly: false, richAt: 15)),
    ('+payall', (ai) => _MakeThemPay(ai, pickerOnly: false)),
    ('+pay', (ai) => _MakeThemPay(ai, pickerOnly: true)),
    ('+selftake', _SelfTake.new),
    ('+keepjd', _KeepJackHidden.new),
    ('+bank', _BankSurePoints.new),
    ('+line', _WinAcrossLine.new),
    ('+aloneq', (ai) => _Mined(ai, _Mined.aloneLeadsQueen)),
    ('+second', (ai) => _Mined(ai, _Mined.secondHandLow)),
    ('+pickq2', (ai) => _Mined(ai, _Mined.pickerSecondQueen)),
    ('+noace', (ai) => _Mined(ai, _Mined.noAceIntoPicker)),
    ('+pickq3', (ai) => _Mined(ai, _Mined.pickerSecondQueenLow)),
    ('+alonekeepboss', (ai) => _Mined(ai, _Mined.aloneKeepsBoss)),
    ('+trumpsure', (ai) => _Mined(ai, _Mined.trumpInSure)),
    ('+keepq', (ai) => _Mined(ai, _Mined.keepTopTrump)),
    ('+nofriendall', (ai) => _Mined(ai, _Mined.noOverFriendAll)),
    ('+nofriend', (ai) => _Mined(ai, _Mined.noOverFriendSafe)),
    ('+hilead', (ai) => _Mined(ai, _Mined.pickerLeadsHighest)),
    ('+lead7', (ai) => _Mined(ai, _Mined.pickerLeadsSeven)),
  ]) {
    if (spec.endsWith(suffix)) {
      return wrap(makeAi(spec.substring(0, spec.length - suffix.length), seed));
    }
  }
  if (spec.endsWith('+last')) {
    return _LastPicks(makeAi(spec.substring(0, spec.length - 5), seed));
  }
  if (spec == 'strongest') {
    return const AiFactory().createAi(AiKind.strongest, config, seed: seed);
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

/// The shipped bury and chop rule with one setting changed.
class _BuryOverride implements ISheepheadAi {
  _BuryOverride(
    this._inner, {
    int aceKeepWorth = 12,
    List<int> chopCounts = const [31, 33, 32, 31],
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

/// Candidate A from the v11 review triage: a picker (or stealer) who has
/// taken no trick and plays last to one they can win takes it, with their
/// weakest winning card, rather than letting a friend have it: otherwise
/// the no-trick penalty costs them 4 points to each player.
class _SelfTake implements ISheepheadAi {
  _SelfTake(this._inner);
  final ISheepheadAi _inner;
  static final _trump = TrumpEvaluator(config.trumpOrder);
  static final _values = CardValues(_trump, TrickResolver(_trump));

  @override
  CommandDto decidePlay(PlayerViewDto v) {
    final chosen = _inner.decidePlay(v);
    if (!v.isIPicker && !v.isIStealer) return chosen;
    if (chosen is! PlayCardCommandDto) return chosen;
    final phase = v.phase as TrickPlayPhaseViewDto;
    if (phase.trick.length != 3) return chosen;
    if (phase.history.any((t) => t.winnerId == v.id)) return chosen;
    final lead = phase.trick.first.card;
    var winning = lead;
    for (final p in phase.trick.skip(1)) {
      if (_values.beats(p.card, winning, lead)) winning = p.card;
    }
    if (_values.beats(chosen.card, winning, lead)) return chosen;
    final winners = [
      for (final c in phase.legalCards)
        if (_values.beats(c, winning, lead)) c,
    ];
    if (winners.isEmpty) return chosen;
    return PlayCardCommandDto(playerId: v.id, card: _values.weakest(winners));
  }

  @override
  CommandDto decidePick(PlayerViewDto v) => _inner.decidePick(v);
  @override
  CommandDto decideBury(PlayerViewDto v) => _inner.decideBury(v);
  @override
  CommandDto declareSteal(PlayerViewDto v) => _inner.declareSteal(v);
}

/// Feedback 2026-12-07: a picker secretly holding the J♦ who would lead
/// it leads their lowest other jack (else lowest other trump) instead, so
/// the defenders still can't be sure the picker is alone. Retests v7's
/// candidate K now that defenders read the partner (v9.1's doubt limit).
class _KeepJackHidden implements ISheepheadAi {
  _KeepJackHidden(this._inner);
  final ISheepheadAi _inner;
  static final _trump = TrumpEvaluator(config.trumpOrder);
  static final _values = CardValues(_trump, TrickResolver(_trump));

  @override
  CommandDto decidePlay(PlayerViewDto v) {
    final chosen = _inner.decidePlay(v);
    if (!v.isIPicker || v.isIGoingAlone) return chosen;
    if (chosen is! PlayCardCommandDto || chosen.card != config.partnerCard) {
      return chosen;
    }
    final phase = v.phase as TrickPlayPhaseViewDto;
    if (phase.trick.isNotEmpty) return chosen;
    final others = [
      for (final c in phase.legalCards)
        if (_values.isTrump(c) && c != config.partnerCard) c,
    ];
    if (others.isEmpty) return chosen;
    final jacks = others.where((c) => c.rank == Rank.jack).toList();
    return PlayCardCommandDto(
      playerId: v.id,
      card: _values.weakest(jacks.isEmpty ? others : jacks),
    );
  }

  @override
  CommandDto decidePick(PlayerViewDto v) => _inner.decidePick(v);
  @override
  CommandDto decideBury(PlayerViewDto v) => _inner.decideBury(v);
  @override
  CommandDto declareSteal(PlayerViewDto v) => _inner.declareSteal(v);
}

/// Points-target candidate B1: playing last with a card that wins, win with
/// the richest winning card (not a queen, jack or the 7♦, which win tricks
/// later), banking points in a trick that can't be lost.
class _BankSurePoints implements ISheepheadAi {
  _BankSurePoints(this._inner);
  final ISheepheadAi _inner;
  static final _trump = TrumpEvaluator(config.trumpOrder);
  static final _values = CardValues(_trump, TrickResolver(_trump));

  static bool _isPower(Card c) =>
      _values.isTrump(c) &&
      (c.rank == Rank.queen || c.rank == Rank.jack || c.rank == Rank.seven);

  @override
  CommandDto decidePlay(PlayerViewDto v) {
    final chosen = _inner.decidePlay(v);
    if (chosen is! PlayCardCommandDto) return chosen;
    final phase = v.phase as TrickPlayPhaseViewDto;
    if (phase.trick.length != 3) return chosen;
    final lead = phase.trick.first.card;
    var winning = lead;
    for (final p in phase.trick.skip(1)) {
      if (_values.beats(p.card, winning, lead)) winning = p.card;
    }
    if (!_values.beats(chosen.card, winning, lead)) return chosen;
    final rich = [
      for (final c in phase.legalCards)
        if (!_isPower(c) && _values.beats(c, winning, lead)) c,
    ];
    if (rich.isEmpty) return chosen;
    final card = _values.richest(rich);
    if (_values.points(card) <= _values.points(chosen.card)) return chosen;
    return PlayCardCommandDto(playerId: v.id, card: card);
  }

  @override
  CommandDto decidePick(PlayerViewDto v) => _inner.decidePick(v);
  @override
  CommandDto decideBury(PlayerViewDto v) => _inner.decideBury(v);
  @override
  CommandDto declareSteal(PlayerViewDto v) => _inner.declareSteal(v);
}

/// Points-target candidate B2: following with an enemy still to play,
/// when taking this trick would carry my side over its next scoring line
/// (picking side 31, 61, 91; defenders 30, 60, 90), win it with the
/// strongest winning card rather than the cheapest.
class _WinAcrossLine implements ISheepheadAi {
  _WinAcrossLine(this._inner);
  final ISheepheadAi _inner;
  static final _reader = tableReader();
  static final _trump = TrumpEvaluator(config.trumpOrder);
  static final _values = CardValues(_trump, TrickResolver(_trump));

  @override
  CommandDto decidePlay(PlayerViewDto v) {
    final chosen = _inner.decidePlay(v);
    if (chosen is! PlayCardCommandDto || v.isLeaster) return chosen;
    final phase = v.phase as TrickPlayPhaseViewDto;
    if (phase.trick.isEmpty) return chosen;
    final read = _reader.read(v, phase);
    if (!read.playersAfter.any((id) => !read.friends.contains(id))) {
      return chosen;
    }
    final lines = read.role == PlayRole.defender
        ? const [30, 60, 90]
        : const [31, 61, 91];
    final now = read.sidePoints;
    final next = lines.where((l) => l > now).firstOrNull;
    if (next == null) return chosen;
    final lead = phase.trick.first.card;
    var winning = lead;
    for (final p in phase.trick.skip(1)) {
      if (_values.beats(p.card, winning, lead)) winning = p.card;
    }
    final winners = [
      for (final c in phase.legalCards)
        if (_values.beats(c, winning, lead)) c,
    ];
    if (winners.isEmpty) return chosen;
    final card = _values.strongest(winners);
    if (now + read.trickPoints + _values.points(card) < next) return chosen;
    if (card == chosen.card) return chosen;
    return PlayCardCommandDto(playerId: v.id, card: card);
  }

  @override
  CommandDto decidePick(PlayerViewDto v) => _inner.decidePick(v);
  @override
  CommandDto decideBury(PlayerViewDto v) => _inner.decideBury(v);
  @override
  CommandDto declareSteal(PlayerViewDto v) => _inner.declareSteal(v);
}

/// The shipped rules AI (v17), rebuilt from AiFactory's principle list so
/// each recent change can be switched off (`cur-take`, `cur-keep`,
/// `cur-bank`) and the partner read trusted from another percent
/// (`cur@70`: an over-reader). Plain `cur` must play exactly like `v6`
/// (the engine's own rules AI); check that after any change to AiFactory.
ISheepheadAi _current(
  int seed, {
  int trust = 90,
  bool isTakeOn = true,
  bool isKeepOn = true,
  bool isBankOn = true,
  bool isSecondOn = true,
  bool isPickqOn = true,
  bool isKeepqOn = true,
  bool isTrumpsureOn = true,
}) {
  final base = const AiFactory().createAi(AiKind.rules, config, seed: seed);
  final trump = TrumpEvaluator(config.trumpOrder);
  final values = CardValues(trump, TrickResolver(trump));
  final names = CardNames(values);
  IAdvisor play = MakeThemPay(
    PrincipledPlayAdvisor(
      TableReader(
        config,
        values,
        PartnerReader(config, values),
        partnerOddsToTrust: trust,
      ),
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
        if (isTakeOn) PickerTakesATrick(values),
        SafeSchmear(values, names, isTrumpCounted: true, partnerDoubtLimit: 30),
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
  if (isKeepOn) play = KeepPartnerCardHidden(play, values, config.partnerCard);
  if (isBankOn) play = BankSurePoints(play, values);
  if (isPickqOn) play = PickerSecondQueen(play, tableReader(), values);
  if (isSecondOn) play = SecondHandLow(play, tableReader(), values);
  if (isKeepqOn) play = KeepTopTrump(play, tableReader(), values);
  if (isTrumpsureOn) play = TrumpInSure(play, tableReader(), values);
  return PlayOverrideAi(base, (v) => play.advise(v)!.command);
}

final _bTrump = TrumpEvaluator(config.trumpOrder);
final _bValues = CardValues(_bTrump, TrickResolver(_bTrump));

/// A beginner's card play, reading nothing from the table: lead the
/// highest trump while holding two or more, else a fail ace, else the
/// cheapest card; following, win with the strongest card that wins (always
/// trump in high), else throw the cheapest card, schmearing the richest
/// fail card only onto a trick the picker is not winning.
CommandDto _beginnerPlay(PlayerViewDto v) {
  final phase = v.phase as TrickPlayPhaseViewDto;
  final legal = phase.legalCards;
  Card pick() {
    if (phase.trick.isEmpty) {
      final trump = legal.where(_bValues.isTrump).toList();
      if (trump.length >= 2) return _bValues.strongest(trump);
      final aces = [
        for (final c in legal)
          if (!_bValues.isTrump(c) && c.rank == Rank.ace) c,
      ];
      return aces.isNotEmpty ? aces.first : _bValues.cheapest(legal);
    }
    final lead = phase.trick.first;
    var winning = lead;
    for (final p in phase.trick.skip(1)) {
      if (_bValues.beats(p.card, winning.card, lead.card)) winning = p;
    }
    final winners = [
      for (final c in legal)
        if (_bValues.beats(c, winning.card, lead.card)) c,
    ];
    if (winners.isNotEmpty) return _bValues.strongest(winners);
    final picker = v.isIPicker
        ? v.id
        : v.opponents.where((o) => o.isPicker).firstOrNull?.id;
    final fail = legal.where((c) => !_bValues.isTrump(c)).toList();
    if (winning.playerId != picker && !v.isIPicker && fail.isNotEmpty) {
      return _bValues.richest(fail);
    }
    return _bValues.cheapest(legal);
  }

  return PlayCardCommandDto(playerId: v.id, card: pick());
}

/// Candidates from counterfactual mining (mine.dart, 2026-12-09). Each
/// rule looks at the AI's chosen card and the table read and may switch it.
class _Mined implements ISheepheadAi {
  _Mined(this._inner, this._rule);
  final ISheepheadAi _inner;
  final Card? Function(TableReadDto r, Card chosen) _rule;
  static final _reader = tableReader();
  static final _trump = TrumpEvaluator(config.trumpOrder);
  static final _values = CardValues(_trump, TrickResolver(_trump));

  static bool _isTop(Card c) =>
      _values.isTrump(c) &&
      (c.rank == Rank.seven || (c.rank == Rank.queen && c.suit == Suit.clubs));
  static bool _isQueen(Card c) =>
      _values.isTrump(c) && c.rank == Rank.queen && !_isTop(c);
  static bool _isLowDiamond(Card c) =>
      _values.isTrump(c) &&
      !_isTop(c) &&
      c.rank != Rank.queen &&
      c.rank != Rank.jack &&
      c.rank != Rank.ace &&
      c.rank != Rank.ten;
  static bool _isPointDiamond(Card c) =>
      _values.isTrump(c) && (c.rank == Rank.ace || c.rank == Rank.ten);
  static Card? _lowest(Iterable<Card> cs) =>
      cs.isEmpty ? null : _values.weakest(cs.toList());

  /// A picker going alone, leading a trump below the queens, leads their
  /// lowest queen instead (mined: +0.4 to +3.7 a decision).
  static Card? aloneLeadsQueen(TableReadDto r, Card chosen) {
    if (r.role != PlayRole.picker || !r.isGoingAlone || r.trick.isNotEmpty) {
      return null;
    }
    if (!_values.isTrump(chosen) || _isQueen(chosen) || _isTop(chosen)) {
      return null;
    }
    return _lowest(r.legalCards.where(_isQueen));
  }

  /// Second hand low: a defender second to an empty trick an enemy is
  /// winning doesn't spend a queen (or Q♣/7♦) on it; plays the lowest low
  /// diamond instead (mined: +0.9 to +1.0).
  static Card? secondHandLow(TableReadDto r, Card chosen) {
    if (r.role != PlayRole.defender || r.trick.length != 1) return null;
    final w = r.winning;
    if (w == null || r.friends.contains(w.playerId) || r.trickPoints >= 10) {
      return null;
    }
    if (!(_isQueen(chosen) || _isTop(chosen))) return null;
    if (!r.winningCards.contains(chosen)) return null;
    return _lowest(r.legalCards.where(_isLowDiamond));
  }

  /// The picker second to a trick an enemy is winning with 10+ points on
  /// it takes it with the lowest winning queen, not the A♦ or 10♦ (mined:
  /// +0.8 to +2.8).
  static Card? pickerSecondQueen(TableReadDto r, Card chosen) {
    if (r.role != PlayRole.picker || r.trick.length != 1) return null;
    final w = r.winning;
    if (w == null || r.friends.contains(w.playerId) || r.trickPoints < 10) {
      return null;
    }
    if (!_isPointDiamond(chosen) || !r.winningCards.contains(chosen)) {
      return null;
    }
    return _lowest(r.winningCards.where((c) => _isQueen(c) || _isTop(c)));
  }

  /// A defender on lead with the picker last doesn't lead a fail ace into
  /// them; leads the cheapest low fail card instead (mined: +0.27).
  static Card? noAceIntoPicker(TableReadDto r, Card chosen) {
    if (r.role != PlayRole.defender || r.trick.isNotEmpty) return null;
    if (!r.isPickerLast || _values.isTrump(chosen)) return null;
    if (chosen.rank != Rank.ace) return null;
    final low = [
      for (final c in r.legalCards)
        if (!_values.isTrump(c) &&
            c.rank != Rank.ace &&
            c.rank != Rank.ten &&
            c.rank != Rank.king)
          c,
    ];
    return low.isEmpty ? null : _values.cheapest(low);
  }

  /// A friend is winning and the chosen card would take the trick from
  /// them: give them points instead (richest fail card that doesn't win,
  /// else the weakest card that doesn't win). [safeOnly]: only when no one
  /// still to play can take it from the friend, and not when last.
  static Card? _noOverFriend(TableReadDto r, Card chosen, bool safeOnly) {
    final w = r.winning;
    if (w == null || !r.friends.contains(w.playerId)) return null;
    if (!r.winningCards.contains(chosen)) return null;
    if (safeOnly && (r.playersAfter.isEmpty || !r.isWinnerSafe)) return null;
    final rest = [
      for (final c in r.legalCards)
        if (!r.winningCards.contains(c)) c,
    ];
    if (rest.isEmpty) return null;
    final fail = rest.where((c) => !_values.isTrump(c)).toList();
    return fail.isNotEmpty ? _values.richest(fail) : _values.weakest(rest);
  }

  /// The picker second to a trick an enemy is winning with 10+ points on
  /// it, about to take it with a low diamond (below the jacks, not A♦/10♦),
  /// takes it with the lowest queen or better instead: two players still to
  /// play could overtrump (from the look-ahead study, 2026-12-19).
  static Card? pickerSecondQueenLow(TableReadDto r, Card chosen) {
    if (r.role != PlayRole.picker || r.trick.length != 1) return null;
    final w = r.winning;
    if (w == null || r.friends.contains(w.playerId) || r.trickPoints < 10) {
      return null;
    }
    if (!_isLowDiamond(chosen) || !r.winningCards.contains(chosen)) {
      return null;
    }
    return _lowest(r.winningCards.where((c) => _isQueen(c) || _isTop(c)));
  }

  /// A picker going alone, on lead, about to cash the boss (Q♣ or 7♦),
  /// leads their lowest queen instead and keeps the boss (from the
  /// look-ahead study, 2026-12-19).
  static Card? aloneKeepsBoss(TableReadDto r, Card chosen) {
    if (r.role != PlayRole.picker || !r.isGoingAlone || r.trick.isNotEmpty) {
      return null;
    }
    if (!_isTop(chosen) || r.bossTrump != chosen) return null;
    return _lowest(r.legalCards.where(_isQueen));
  }

  /// A defender trumping in to save a friend's trick, an enemy still to
  /// play, uses a trump no unseen trump can beat (the cheapest such), not a
  /// cheaper one the enemy can overtrump.
  static Card? trumpInSure(TableReadDto r, Card chosen) {
    final w = r.winning;
    if (r.role == PlayRole.picker || w == null) return null;
    if (!r.friends.contains(w.playerId)) return null;
    if (r.playersAfter.every(r.friends.contains)) return null;
    if (!_values.isTrump(chosen) || _values.isTrump(w.card)) return null;
    final out = r.outstandingTrump;
    if (out.isEmpty) return null;
    final top = _values.trumpRank(out.first)!;
    if (_values.trumpRank(chosen)! > top) return null;
    final sure = [
      for (final c in r.legalCards)
        if (_values.isTrump(c) && _values.trumpRank(c)! > top) c,
    ];
    return sure.isEmpty ? null : _values.weakest(sure);
  }

  /// A friend's trick is safe: don't schmear the Q♣, 7♦ or a queen onto it
  /// while a lower card is legal; give the richest lower card instead.
  static Card? keepTopTrump(TableReadDto r, Card chosen) {
    final w = r.winning;
    if (r.role == PlayRole.picker || w == null) return null;
    if (!r.friends.contains(w.playerId) || !r.isWinnerSafe) return null;
    if (!(_isQueen(chosen) || _isTop(chosen))) return null;
    final lower = [
      for (final c in r.legalCards)
        if (!_isQueen(c) && !_isTop(c)) c,
    ];
    return lower.isEmpty ? null : _values.richest(lower);
  }

  /// Don't take a trick from a friend, ever.
  static Card? noOverFriendAll(TableReadDto r, Card chosen) =>
      _noOverFriend(r, chosen, false);

  /// Don't take a trick from a friend no one after can beat.
  static Card? noOverFriendSafe(TableReadDto r, Card chosen) =>
      _noOverFriend(r, chosen, true);

  /// The picker on lead, leading a lower trump while holding more, leads
  /// their highest trump instead (undoes PickerLeadsJack).
  static Card? pickerLeadsHighest(TableReadDto r, Card chosen) {
    if (r.role != PlayRole.picker || r.trick.isNotEmpty) return null;
    final trump = r.legalCards.where(_values.isTrump).toList();
    if (trump.length < 2 || !_values.isTrump(chosen)) return null;
    final best = _values.strongest(trump);
    return best == chosen ? null : best;
  }

  /// As [pickerLeadsHighest], only when that highest trump is the 7♦.
  static Card? pickerLeadsSeven(TableReadDto r, Card chosen) {
    final best = pickerLeadsHighest(r, chosen);
    return best == const Card(Suit.diamonds, Rank.seven) ? best : null;
  }

  @override
  CommandDto decidePlay(PlayerViewDto v) {
    final chosen = _inner.decidePlay(v);
    final phase = v.phase;
    if (chosen is! PlayCardCommandDto || phase is! TrickPlayPhaseViewDto) {
      return chosen;
    }
    if (v.isLeaster) return chosen;
    final card = _rule(_reader.read(v, phase), chosen.card);
    return card == null
        ? chosen
        : PlayCardCommandDto(playerId: v.id, card: card);
  }

  @override
  CommandDto decidePick(PlayerViewDto v) => _inner.decidePick(v);
  @override
  CommandDto decideBury(PlayerViewDto v) => _inner.decideBury(v);
  @override
  CommandDto declareSteal(PlayerViewDto v) => _inner.declareSteal(v);
}
