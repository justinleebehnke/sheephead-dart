import 'package:sheephead_engine/sheephead_engine.dart';

import 'card_guide.dart';

/// Counting aids, worked out from the tricks every player has seen.

/// Every card played this hand, the trick on the table included; null
/// outside trick play.
Set<Card>? playedCards(PlayerViewDto view) => switch (view.phase) {
  TrickPlayPhaseViewDto p => {
    for (final t in p.history)
      for (final play in t.plays) play.card,
    for (final play in p.trick) play.card,
  },
  _ => null,
};

/// How many trump have been played this hand (of 14); null outside trick
/// play.
int? trumpPlayed(PlayerViewDto view) =>
    playedCards(view)?.where(isTrumpCard).length;

/// Card points each player has taken in tricks this hand; null outside
/// trick play.
Map<PlayerId, int>? handPoints(PlayerViewDto view) => switch (view.phase) {
  TrickPlayPhaseViewDto p => _sums(p.history),
  _ => null,
};

Map<PlayerId, int> _sums(List<TakenTrickDto> history) {
  final sums = <PlayerId, int>{};
  for (final t in history) {
    sums[t.winnerId] = (sums[t.winnerId] ?? 0) + t.points;
  }
  return sums;
}
