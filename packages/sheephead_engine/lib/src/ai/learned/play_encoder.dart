import 'dart:math';

import '../../card.dart';
import '../../game_config.dart';
import '../../phase_view.dto.dart';
import '../../player_id.dart';
import '../../player_view.dto.dart';
import '../../relative_seat.dart';
import '../principles/partner_reader.interface.dart';
import '../principles/table_read.dto.dart';
import 'play_encoder.interface.dart';

/// The 280 features the card-play network was trained on, exactly as the
/// training pipeline wrote them. Seats are relative: the viewer 0, then
/// left, across, right. Every value is rounded to a step of 1/255, because
/// training stored features as bytes.
class PlayEncoder implements IPlayEncoder {
  PlayEncoder(GameConfig config, this._partners)
    : _slot = {
        for (final (i, card) in config.deckComposition.cards.indexed) card: i,
      };

  final IPartnerReader _partners;
  final Map<Card, int> _slot;

  static const featureCount = 280;

  @override
  int indexOf(Card card) => _slot[card]!;

  @override
  List<double> encode(
    PlayerViewDto view,
    TrickPlayPhaseViewDto phase,
    TableReadDto read,
  ) {
    final f = List<double>.filled(featureCount, 0);
    final seat = <PlayerId, int>{
      view.id: 0,
      for (final o in view.opponents)
        o.id: switch (o.seat) {
          RelativeSeat.left => 1,
          RelativeSeat.across => 2,
          RelativeSeat.right => 3,
        },
    };
    var o = 0;
    void mark(Iterable<Card> cards, int at) {
      for (final c in cards) {
        f[at + _slot[c]!] = 1;
      }
    }

    mark(view.hand, o);
    o += 26;
    mark(phase.legalCards, o);
    o += 26;
    // The cards on the table, by the seat that played them (left..right).
    for (final play in phase.trick) {
      f[o + (seat[play.playerId]! - 1) * 26 + _slot[play.card]!] = 1;
    }
    o += 78;
    // Every card played in earlier tricks, by seat, and the card points
    // each seat has taken.
    final taken = List<double>.filled(4, 0);
    for (final trick in phase.history) {
      for (final play in trick.plays) {
        f[o + seat[play.playerId]! * 26 + _slot[play.card]!] = 1;
      }
      taken[seat[trick.winnerId]!] += trick.points / 120;
    }
    o += 104;
    final picker = view.isIPicker
        ? 0
        : view.opponents
              .where((x) => x.isPicker)
              .map((x) => seat[x.id]!)
              .firstOrNull;
    if (picker != null) f[o + picker] = 1;
    o += 4;
    final partner = view.isIPartner && read.isPartnerRevealed
        ? 0
        : view.opponents
              .where((x) => x.isPartner)
              .map((x) => seat[x.id]!)
              .firstOrNull;
    if (partner != null) f[o + partner] = 1;
    o += 4;
    for (final flag in [
      view.isIPicker,
      view.isIPartner,
      read.isGoingAlone,
      view.isLeaster,
      view.isDoublesHand,
      read.isPartnerRevealed,
      read.isPickerLast,
    ]) {
      f[o++] = flag ? 1 : 0;
    }
    for (final e in _partners.estimate(view)) {
      final s = seat[e.playerId]!;
      if (s > 0) f[o + s - 1] = e.percent / 100;
    }
    o += 3;
    f[o + phase.trick.length] = 1;
    o += 4;
    f[o + min(phase.history.length, 5)] = 1;
    o += 6;
    f[o++] = read.trickPoints / 45;
    final winning = read.winning;
    if (winning != null) f[o + seat[winning.playerId]!] = 1;
    o += 4;
    f[o++] = winning != null && read.friends.contains(winning.playerId) ? 1 : 0;
    f[o++] = read.isWinnerUnbeatable ? 1 : 0;
    for (final id in read.friends) {
      final s = seat[id]!;
      if (s > 0) f[o + s - 1] = 1;
    }
    o += 3;
    f[o++] = read.outstandingTrump.length / 14;
    for (final suit in read.pickerVoidSuits) {
      if (suit != Suit.diamonds) {
        f[o + const [Suit.clubs, Suit.spades, Suit.hearts].indexOf(suit)] = 1;
      }
    }
    o += 3;
    for (var i = 0; i < 4; i++) {
      f[o + i] = taken[i];
    }
    return [for (final x in f) (x.clamp(0, 1) * 255).round() / 255];
  }
}
