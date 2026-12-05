// Scratch: v10 with counted steals and chops, for self-consistent labels.
// Set by environment: STEAL=<threshold> and CHOP=<1st>,<2nd>,<3rd>,<dealer>
// (the count of the six cards kept after the bury). Unset keeps v10's own.
import 'dart:io';

import 'package:sheephead_engine/sheephead_engine.dart';

const _jd = Card(Suit.diamonds, Rank.jack);
const _top = [
  Card(Suit.clubs, Rank.queen),
  Card(Suit.diamonds, Rank.seven),
  Card(Suit.spades, Rank.queen),
];
final _trump = TrumpEvaluator(GameConfig.spitzer4().trumpOrder);

int count(Iterable<Card> cards) => cards.fold(0, (s, c) {
  if (c == _jd) return s - 1;
  if (_trump.isTrump(c)) {
    return s + 5 + (c == _top[0] ? 4 : (_top.contains(c) ? 2 : 0));
  }
  return s + (c.rank == Rank.ace || c.rank == Rank.ten ? 1 : 0);
});

final int? _steal = int.tryParse(Platform.environment['STEAL'] ?? '');
final List<int>? _chop = Platform.environment['CHOP']
    ?.split(',')
    .map(int.parse)
    .toList();

/// [base] with the environment's steal and chop rules, if set.
ISheepheadAi v11(ISheepheadAi base) =>
    _steal == null && _chop == null ? base : _V11(base);

class _V11 implements ISheepheadAi {
  _V11(this._base);
  final ISheepheadAi _base;

  @override
  CommandDto decidePick(PlayerViewDto v) => _base.decidePick(v);

  @override
  CommandDto declareSteal(PlayerViewDto v) {
    final t = _steal;
    if (t == null) return _base.declareSteal(v);
    return count(v.hand) >= t
        ? StealCommandDto(v.id)
        : DeclineStealCommandDto(v.id);
  }

  @override
  CommandDto decideBury(PlayerViewDto v) {
    final base = _base.decideBury(v) as BuryCommandDto;
    final chop = _chop;
    if (chop == null) return base;
    final phase = v.phase as BuryPhaseViewDto;
    if (!phase.isChopAllowed) return base;
    if (base.cards.any(phase.announcedBuryCards.contains)) return base;
    final seat = v.opponents.where((o) => o.isPassed).length.clamp(0, 3);
    final kept = v.hand.where((c) => !base.cards.contains(c));
    return BuryCommandDto(
      playerId: v.id,
      cards: base.cards,
      chop: count(kept) >= chop[seat],
    );
  }

  @override
  CommandDto decidePlay(PlayerViewDto v) => _base.decidePlay(v);
}
