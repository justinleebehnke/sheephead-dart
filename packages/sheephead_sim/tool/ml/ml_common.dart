// Scratch: shared by the logger and the learned player, so training and play
// see exactly the same features.
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:sheephead_engine/sheephead_engine.dart';

final GameConfig config = GameConfig.spitzer4();
final List<Card> deck = config.deckComposition.cards;
final Map<Card, int> cardIndex = {
  for (var i = 0; i < deck.length; i++) deck[i]: i,
};

final IPartnerReader partnerReader = () {
  final trump = TrumpEvaluator(config.trumpOrder);
  return PartnerReader.forNetwork(
    config,
    CardValues(trump, TrickResolver(trump)),
  );
}();

ITableReader tableReader() {
  final trump = TrumpEvaluator(config.trumpOrder);
  final values = CardValues(trump, TrickResolver(trump));
  return TableReader(
    config,
    values,
    PartnerReader.forNetwork(config, values),
    partnerOddsToTrust: 90,
  );
}

/// Relative seat index: me 0, left 1, across 2, right 3.
Map<PlayerId, int> seatsOf(PlayerViewDto v) => {
  v.id: 0,
  for (final o in v.opponents)
    o.id: switch (o.seat) {
      RelativeSeat.left => 1,
      RelativeSeat.across => 2,
      RelativeSeat.right => 3,
    },
};

const featureCount = 280;

/// The deciding player's view, flattened. Layout documented inline.
List<double> encode(PlayerViewDto v, TrickPlayPhaseViewDto p, TableReadDto r) {
  final f = List<double>.filled(featureCount, 0);
  final seat = seatsOf(v);
  var o = 0;
  void cards(Iterable<Card> cs, int at) {
    for (final c in cs) {
      f[at + cardIndex[c]!] = 1;
    }
  }

  cards(v.hand, o); // hand
  o += 26;
  cards(p.legalCards, o); // legal
  o += 26;
  for (final x in p.trick) {
    f[o + (seat[x.playerId]! - 1) * 26 + cardIndex[x.card]!] =
        1; // trick by seat 1..3
  }
  o += 78;
  final taken = List<double>.filled(4, 0);
  for (final t in p.history) {
    for (final x in t.plays) {
      f[o + seat[x.playerId]! * 26 + cardIndex[x.card]!] =
          1; // played earlier, seat 0..3
    }
    taken[seat[t.winnerId]!] += t.points / 120;
  }
  o += 104;
  final picker = v.isIPicker
      ? 0
      : v.opponents
            .where((x) => x.isPicker)
            .map((x) => seat[x.id]!)
            .firstOrNull;
  if (picker != null) f[o + picker] = 1;
  o += 4;
  final partner = v.isIPartner && r.isPartnerRevealed
      ? 0
      : v.opponents
            .where((x) => x.isPartner)
            .map((x) => seat[x.id]!)
            .firstOrNull;
  if (partner != null) f[o + partner] = 1;
  o += 4;
  for (final b in [
    v.isIPicker,
    v.isIPartner,
    r.isGoingAlone,
    v.isLeaster,
    v.isDoublesHand,
    r.isPartnerRevealed,
    r.isPickerLast,
  ]) {
    f[o++] = b ? 1 : 0;
  }
  for (final e in partnerReader.estimate(v)) {
    final s = seat[e.playerId]!;
    if (s > 0) f[o + s - 1] = e.percent / 100;
  }
  o += 3;
  f[o + p.trick.length] = 1;
  o += 4;
  f[o + min(p.history.length, 5)] = 1;
  o += 6;
  f[o++] = r.trickPoints / 45;
  final w = r.winning;
  if (w != null) f[o + seat[w.playerId]!] = 1;
  o += 4;
  f[o++] = w != null && r.friends.contains(w.playerId) ? 1 : 0;
  f[o++] = r.isWinnerUnbeatable ? 1 : 0;
  for (final id in r.friends) {
    final s = seat[id]!;
    if (s > 0) f[o + s - 1] = 1;
  }
  o += 3;
  f[o++] = r.outstandingTrump.length / 14;
  for (final s in r.pickerVoidSuits) {
    if (s != Suit.diamonds)
      f[o + [Suit.clubs, Suit.spades, Suit.hearts].indexOf(s)] = 1;
  }
  o += 3;
  for (var i = 0; i < 4; i++) {
    f[o + i] = taken[i];
  }
  o += 4;
  assert(o == featureCount);
  return f;
}

/// A plain MLP read from weights.json: [{w: [[out x in]], b: [out]}...],
/// ReLU between layers, one logit per card. Weights are flat Float64Lists.
class Mlp {
  Mlp(this.layers);
  factory Mlp.load(String path) {
    final js = jsonDecode(File(path).readAsStringSync()) as List;
    return Mlp([
      for (final l in js)
        () {
          final rows = l['w'] as List;
          final ins = (rows.first as List).length;
          final w = Float64List(rows.length * ins);
          for (var i = 0; i < rows.length; i++) {
            final r = rows[i] as List;
            for (var j = 0; j < ins; j++) {
              w[j * rows.length + i] = (r[j] as num).toDouble(); // input-major
            }
          }
          return (
            w,
            Float64List.fromList([
              for (final x in l['b'] as List) (x as num).toDouble(),
            ]),
            ins,
          );
        }(),
    ]);
  }
  final List<(Float64List, Float64List, int)> layers;

  List<double> forward(List<double> x) {
    var h = Float64List.fromList(x);
    for (var li = 0; li < layers.length; li++) {
      final (w, b, ins) = layers[li];
      final out = Float64List(b.length);
      // Input-major: skip zero inputs (most features are 0).
      for (var i = 0; i < b.length; i++) {
        out[i] = b[i];
      }
      final outs = b.length;
      for (var j = 0; j < ins; j++) {
        final hj = h[j];
        if (hj == 0) continue;
        final base = j * outs;
        for (var i = 0; i < outs; i++) {
          out[i] += w[base + i] * hj;
        }
      }
      if (li < layers.length - 1) {
        for (var i = 0; i < out.length; i++) {
          if (out[i] < 0) out[i] = 0;
        }
      }
      h = out;
    }
    return h;
  }
}

/// Rules AI for pick/bury/steal; [play] decides the card.
class PlayOverrideAi implements ISheepheadAi {
  PlayOverrideAi(this.base, this.play);
  final ISheepheadAi base;
  final CommandDto Function(PlayerViewDto) play;
  @override
  CommandDto decidePick(PlayerViewDto v) => base.decidePick(v);
  @override
  CommandDto decideBury(PlayerViewDto v) => base.decideBury(v);
  @override
  CommandDto declareSteal(PlayerViewDto v) => base.declareSteal(v);
  @override
  CommandDto decidePlay(PlayerViewDto v) => play(v);
}
