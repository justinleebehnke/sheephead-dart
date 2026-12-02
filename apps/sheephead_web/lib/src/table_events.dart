import 'package:sheephead_engine/sheephead_engine.dart';

import 'card_guide.dart';

/// The big moments of a hand, each shown with its own animation.
enum TableEventKind {
  picked,
  chopped,
  buriedJack,
  partnerRevealed,
  stole,
  bigTrick,
}

/// One big moment: what happened, to whom, and for a big trick its points.
class TableEvent {
  const TableEvent(this.kind, this.who, {this.points = 0});
  final TableEventKind kind;
  final PlayerId who;
  final int points;
}

/// A trick worth more than this is worth a moment of its own.
const bigTrickPoints = 30;

/// What one player has become this hand, as the viewer can see it.
typedef _Roles = ({
  bool picked,
  bool alone,
  bool buried,
  bool partner,
  bool stole,
});

Map<PlayerId, _Roles> _roles(PlayerViewDto v) => {
  v.id: (
    picked: v.isIPicker,
    alone: v.isIPicker && v.isIGoingAlone,
    buried: v.isIPartnerCardBuried,
    // A player always knows they are the partner: no reveal for them.
    partner: false,
    stole: v.isIStealer,
  ),
  for (final o in v.opponents)
    o.id: (
      picked: o.isPicker,
      alone: o.isPicker && o.isGoingAlone,
      buried: o.isPartnerCardBuried,
      partner: o.isPartner || o.isHoldingPartnerCard,
      stole: o.isStealer,
    ),
};

/// The big moment, if any, between what the viewer saw and what they see
/// now. One at a time: a steal or a chop outranks the pick it follows.
TableEvent? eventBetween(PlayerViewDto before, PlayerViewDto after) {
  final was = _roles(before);
  final now = _roles(after);
  TableEvent? first(TableEventKind kind, bool Function(_Roles) role) {
    for (final MapEntry(key: id, value: r) in now.entries) {
      final old = was[id];
      if (role(r) && (old == null || !role(old))) return TableEvent(kind, id);
    }
    return null;
  }

  return first(TableEventKind.stole, (r) => r.stole) ??
      first(TableEventKind.buriedJack, (r) => r.buried) ??
      first(TableEventKind.chopped, (r) => r.alone && !r.buried) ??
      first(TableEventKind.picked, (r) => r.picked) ??
      first(TableEventKind.partnerRevealed, (r) => r.partner) ??
      _bigTrick(before, after);
}

TableEvent? _bigTrick(PlayerViewDto before, PlayerViewDto after) {
  final phase = after.phase;
  if (phase is! TrickResultPhaseViewDto) return null;
  if (before.phase is TrickResultPhaseViewDto) return null;
  final cards = [
    phase.cardPlayed,
    for (final o in after.opponents) ?o.cardPlayed,
  ];
  final points = cards.fold<int>(0, (sum, c) => sum + cardPoints(c));
  return points > bigTrickPoints
      ? TableEvent(TableEventKind.bigTrick, phase.trickWinnerId, points: points)
      : null;
}
