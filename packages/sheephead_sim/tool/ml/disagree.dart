// Scratch: v6 self-play; at each of seat 0's real card choices, score every
// legal card by Monte Carlo look-ahead (sample hidden hands consistent with
// what seat 0 has seen, play out the hand with v6 for everyone).
// Writes <out>.x (281 bytes: label=v6 card, features) and <out>.q (26 float32
// utilities per row, NaN for illegal cards).
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:sheephead_engine/sheephead_engine.dart';

import 'ml_common.dart';
import 'players.dart';

final _trump = TrumpEvaluator(config.trumpOrder);
final _values = CardValues(_trump, TrickResolver(_trump));
const _jd = Card(Suit.diamonds, Rank.jack);

Object _cls(Card c) => _values.isTrump(c) ? 'T' : c.suit;

class _SeatZero implements ISheepheadAi {
  _SeatZero(this.base, this.onPlay);
  final ISheepheadAi base;
  final void Function(PlayerViewDto, List<Card>, Card) onPlay;
  List<Card> buried = const [];
  @override
  CommandDto decidePick(PlayerViewDto v) {
    buried = const [];
    return base.decidePick(v);
  }

  @override
  CommandDto decideBury(PlayerViewDto v) {
    final c = base.decideBury(v);
    if (c is BuryCommandDto) buried = c.cards;
    return c;
  }

  @override
  CommandDto declareSteal(PlayerViewDto v) => base.declareSteal(v);
  @override
  CommandDto decidePlay(PlayerViewDto v) {
    final c = base.decidePlay(v) as PlayCardCommandDto;
    onPlay(v, buried, c.card);
    return c;
  }
}

/// Utility of a finished hand for player [me]: the base payout (x3/x9 when
/// alone), the no-trick-pick penalty, plus a small tie-break on card points.
double _utility(
  int me,
  int declarer,
  bool mySide,
  bool alone,
  int pts,
  int sideTricks,
  int declTricks,
) {
  final base = sideTricks == 6
      ? 3
      : sideTricks == 0
      ? -6
      : pts >= 91
      ? 2
      : pts >= 61
      ? 1
      : pts >= 31
      ? -2
      : -4;
  double u;
  if (me == declarer) {
    u = base * (alone ? 9.0 : 1.0);
  } else if (mySide) {
    u = base.toDouble();
  } else {
    u = -base * (alone ? 3.0 : 1.0);
  }
  if (declTricks == 0) u += me == declarer ? -12 : 4;
  return u + 0.01 * (mySide ? pts : 120 - pts);
}

/// Expected utility of each legal card, or null if no deal could be sampled.
List<double>? lookahead(
  PlayerViewDto view,
  List<Card> buried,
  Random rnd,
  int samples,
  CardChoice own,
  CardChoice other,
) {
  final phase = view.phase as TrickPlayPhaseViewDto;
  final legal = phase.legalCards;
  const n = 4;
  final me = view.id.value;
  var declarer = -1, picker = -1;
  var stolen = false, alone = false, jdBuried = false;
  if (view.isIStealer) {
    declarer = me;
    stolen = true;
  }
  if (view.isIPicker) {
    picker = me;
    alone = view.isIGoingAlone;
  }
  for (final o in view.opponents) {
    if (o.isStealer) {
      declarer = o.id.value;
      stolen = true;
    }
    if (o.isPicker) {
      picker = o.id.value;
      alone = o.isGoingAlone;
      jdBuried = o.isPartnerCardBuried;
    }
  }
  if (declarer < 0) declarer = picker;
  if (declarer < 0) return null;
  final hasPartner = !stolen && !alone;

  final played = <Card>{};
  final voids = List.generate(n, (_) => <Object>{});
  final tricks = [
    for (final t in phase.history) t.plays,
    if (phase.trick.isNotEmpty) phase.trick,
  ];
  int? jdPlayer;
  for (final t in tricks) {
    final lead = t.first.card;
    for (final p in t) {
      played.add(p.card);
      if (p.card == _jd) jdPlayer = p.playerId.value;
      if (_cls(p.card) != _cls(lead)) voids[p.playerId.value].add(_cls(lead));
    }
  }
  final done = phase.history.length;
  final need = [
    for (var p = 0; p < n; p++)
      p == me
          ? 0
          : 6 - done - (phase.trick.any((x) => x.playerId.value == p) ? 1 : 0),
  ];
  final knownBury = me == picker && buried.length == 2 ? buried : null;
  final hand = view.hand.toSet();
  final unseen = [
    for (final c in deck)
      if (!hand.contains(c) &&
          !played.contains(c) &&
          !(knownBury?.contains(c) ?? false))
        c,
  ];
  final burySlots = knownBury == null ? 2 : 0;

  final totals = List.filled(legal.length, 0.0);
  var used = 0;
  for (var s = 0; s < samples; s++) {
    final deal = _sample(unseen, need, voids, burySlots, jdBuried, rnd);
    if (deal == null) continue;
    used++;
    final hands = deal.$1;
    hands[me] = [...view.hand];
    final bury = knownBury ?? deal.$2;
    var partner = -1;
    if (hasPartner) {
      for (var p = 0; p < n; p++) {
        if (p != declarer && hands[p].contains(_jd)) partner = p;
      }
      if (jdPlayer != null && jdPlayer != declarer) partner = jdPlayer;
    }
    bool side(int p) => p == declarer || p == partner;
    var pts = 0, st = 0, dt = 0;
    for (final t in phase.history) {
      final w = t.winnerId.value;
      if (side(w)) {
        pts += t.points;
        st++;
      }
      if (w == declarer) dt++;
    }
    for (final c in bury) {
      pts += _values.points(c);
    }
    for (var k = 0; k < legal.length; k++) {
      final r = _rollout(
        [
          for (final h in hands) [...h],
        ],
        phase,
        me,
        legal[k],
        side,
        declarer,
        picker,
        partner,
        alone,
        stolen,
        jdBuried,
        own,
        other,
      );
      totals[k] += _utility(
        me,
        declarer,
        side(me),
        partner < 0,
        pts + r.$1,
        st + r.$2,
        dt + r.$3,
      );
    }
  }
  if (used == 0) return null;
  return [for (final t in totals) t / used];
}

(List<List<Card>>, List<Card>)? _sample(
  List<Card> unseen,
  List<int> need,
  List<Set<Object>> voids,
  int burySlots,
  bool jdBuried,
  Random rnd,
) {
  for (var attempt = 0; attempt < 50; attempt++) {
    final cards = [...unseen]..shuffle(rnd);
    final hands = List.generate(need.length, (_) => <Card>[]);
    final bury = <Card>[];
    if (burySlots > 0 && jdBuried && cards.remove(_jd)) bury.add(_jd);
    var ok = true;
    for (final c in cards) {
      final options = [
        for (var p = 0; p < need.length; p++)
          if (hands[p].length < need[p] && !voids[p].contains(_cls(c))) p,
        if (bury.length < burySlots) -1,
      ];
      if (options.isEmpty) {
        ok = false;
        break;
      }
      final pick = options[rnd.nextInt(options.length)];
      if (pick < 0) {
        bury.add(c);
      } else {
        hands[pick].add(c);
      }
    }
    if (ok) return (hands, bury);
  }
  return null;
}

List<Card> _legal(List<Card> hand, List<PlayedCardDto> cur) {
  if (cur.isEmpty) return hand;
  final lc = _cls(cur.first.card);
  final f = [
    for (final c in hand)
      if (_cls(c) == lc) c,
  ];
  return f.isEmpty ? hand : f;
}

/// Plays out the hand with v6 for every imagined player, each seeing only its
/// own hand and the public play. Returns the picking side's points and tricks
/// and the declarer's own tricks, from now on.
(int, int, int) _rollout(
  List<List<Card>> hands,
  TrickPlayPhaseViewDto phase,
  int me,
  Card first,
  bool Function(int) side,
  int declarer,
  int picker,
  int partner,
  bool alone,
  bool stolen,
  bool jdBuried,
  CardChoice own,
  CardChoice other,
) {
  const n = 4;
  final history = [...phase.history];
  var cur = [...phase.trick];
  Card? must = first;
  var player = me;
  var pts = 0, tricks = 0, decl = 0;
  while (true) {
    Card card;
    if (must != null) {
      card = must;
      must = null;
    } else {
      final legal = _legal(hands[player], cur);
      if (legal.length == 1) {
        card = legal.single;
      } else {
        final v = PlayerViewDto(
          id: PlayerId(player),
          hand: hands[player],
          isMyTurnToAct: true,
          isIPicker: player == picker,
          isIGoingAlone: player == picker && alone,
          isIStealer: stolen && player == declarer,
          isIPartner: player == partner,
          opponents: [
            for (var q = 0; q < n; q++)
              if (q != player)
                SeatedPlayer(
                  id: PlayerId(q),
                  seat: RelativeSeat.values[(q - player - 1) % n],
                  isPassed: false,
                  isDealer: false,
                  isPicker: q == picker,
                  isGoingAlone: q == picker && alone,
                  isStealer: stolen && q == declarer,
                  isPartnerCardBuried: q == picker && jdBuried,
                ),
          ],
          phase: TrickPlayPhaseViewDto(
            trick: cur,
            legalCards: legal,
            history: history,
          ),
        );
        card = (player == me ? own : other)(v);
      }
    }
    hands[player].remove(card);
    cur = [...cur, PlayedCardDto(playerId: PlayerId(player), card: card)];
    if (cur.length == n) {
      final lead = cur.first.card;
      var w = cur.first;
      for (final x in cur.skip(1)) {
        if (_values.beats(x.card, w.card, lead)) w = x;
      }
      final tp = cur.fold(0, (a, x) => a + _values.points(x.card));
      final wi = w.playerId.value;
      if (side(wi)) {
        pts += tp;
        tricks++;
      }
      if (wi == declarer) decl++;
      history.add(TakenTrickDto(plays: cur, winnerId: w.playerId, points: tp));
      player = wi;
      cur = [];
      if (hands[player].isEmpty) break;
    } else {
      player = (player + 1) % n;
    }
  }
  return (pts, tricks, decl);
}

/// Whether [card] would be winning the trick once played onto it.
bool _winsNow(Card card, TrickPlayPhaseViewDto p) {
  if (p.trick.isEmpty) return true;
  final resolver = TrickResolver(_trump);
  final plays = [
    for (final (i, x) in p.trick.indexed)
      TrickPlay(playerIndex: i, card: x.card),
    TrickPlay(playerIndex: p.trick.length, card: card),
  ];
  return resolver.winner(plays) == p.trick.length;
}

String _cls2(Card c) => _values.isTrump(c) ? 'trump' : 'fail';

/// Disagreement study: every seat plays v6; at seat 0's card decisions, ask
/// the network too (or, with WEIGHTS `la`, look-ahead itself: the card it
/// values highest). Where they differ, value both cards by look-ahead and
/// write the situation as one TSV row.
void main(List<String> a) {
  final games = int.parse(a[0]), seed = int.parse(a[1]);
  final samples = int.parse(a[3]);
  final isLa = a[4] == 'la';
  final net = isLa ? null : policy('net:${a[4]}', seed);
  final out = File('${a[2]}.tsv').openSync(mode: FileMode.write);
  final reader = tableReader();
  final advisor = const AiFactory().createAdvisor(config);
  final rnd = Random(seed);
  const ef = EngineFactory();
  const af = AiFactory();
  // The look-ahead playouts use this player: the current best.
  final v6 = policy(a.length > 5 ? a[5] : 'v6', seed);
  var decisions = 0, differ = 0;
  final sw = Stopwatch()..start();
  out.writeStringSync(
    [
          'role',
          'lead',
          'pos',
          'trickNo',
          'revealed',
          'alone',
          'winFriend',
          'unbeatable',
          'trickPts',
          'ledKind',
          'v6card',
          'v6kind',
          'v6pts',
          'netcard',
          'netkind',
          'netpts',
          'netHigher',
          'reason',
          'gain',
          'pickerLast',
          'outTrump',
          'handSize',
          'trick',
          'hand',
          'winningCard',
          'netWinsNow',
          'v6WinsNow',
          'after',
          'bossTrump',
          'myTrump',
        ].join('\t') +
        '\n',
  );
  for (var g = 0; g < games; g++) {
    final s = ef.createSession(config, ef.createShuffler(seed + g));
    final ps = [
      for (var i = 0; i < 4; i++)
        af.createPlayer(s, PlayerId(i), () {
          final base = makeAi(a.length > 5 ? a[5] : 'v6', (seed + g) * 4 + i);
          if (i != 0) return base;
          return _SeatZero(base, (v, buried, chosen) {
            final p = v.phase as TrickPlayPhaseViewDto;
            if (p.legalCards.length < 2 || v.isLeaster) return;
            decisions++;
            final Card mine;
            final List<double>? q;
            if (net != null) {
              mine = net(v);
              if (mine == chosen) return;
              q = lookahead(v, buried, rnd, samples, v6, v6);
              if (q == null) return;
            } else {
              q = lookahead(v, buried, rnd, samples, v6, v6);
              if (q == null) return;
              var best = 0;
              for (var k = 1; k < q.length; k++) {
                if (q[k] > q[best]) best = k;
              }
              mine = p.legalCards[best];
              if (mine == chosen) return;
            }
            differ++;
            final r = reader.read(v, p);
            final qi = p.legalCards.indexOf(chosen),
                qn = p.legalCards.indexOf(mine);
            final lead = p.trick.isEmpty;
            final led = lead
                ? '-'
                : _cls2(p.trick.first.card) == 'trump'
                ? 'trump'
                : p.trick.first.card.suit.name;
            final w = r.winning;
            final reason = advisor.advise(v)?.reasons.join(' ') ?? '';
            out.writeStringSync(
              [
                    r.role.name,
                    lead ? 'lead' : 'follow',
                    p.trick.length,
                    p.history.length + 1,
                    r.isPartnerRevealed,
                    r.isGoingAlone,
                    w != null && r.friends.contains(w.playerId),
                    r.isWinnerUnbeatable,
                    r.trickPoints,
                    led,
                    chosen.label,
                    _cls2(chosen),
                    _trump.cardPoints(chosen),
                    mine.label,
                    _cls2(mine),
                    _trump.cardPoints(mine),
                    _values.isTrump(chosen) && _values.isTrump(mine)
                        ? (_trump.trumpRank(mine)! > _trump.trumpRank(chosen)!
                              ? 'higher'
                              : 'lower')
                        : '-',
                    reason.replaceAll('\t', ' ').replaceAll('\n', ' '),
                    (q[qn] - q[qi]).toStringAsFixed(3),
                    r.isPickerLast,
                    r.outstandingTrump.length,
                    v.hand.length,
                    [for (final x in p.trick) x.card.label].join(' '),
                    [for (final c in v.hand) c.label].join(' '),
                    w?.card.label ?? '-',
                    _winsNow(mine, p),
                    _winsNow(chosen, p),
                    r.playersAfter.length,
                    r.bossTrump?.label ?? '-',
                    v.hand.where(_values.isTrump).length,
                  ].join('\t') +
                  '\n',
            );
          });
        }()),
    ];
    ps.forEach(s.addObserver);
    for (final p in ps) {
      p.onChanged();
    }
    if (g % 50 == 49) {
      stdout.writeln(
        'game ${g + 1} decisions $decisions differ $differ ${sw.elapsed.inSeconds}s',
      );
    }
  }
  out.closeSync();
  stdout.writeln('done decisions $decisions differ $differ');
}
