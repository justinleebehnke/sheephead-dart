// Scratch duel for counted steals and chops: one seat is v10 except that
// it steals only at a count of [steal]+ and, when it buries, chops when the
// six cards it keeps count [chop by seat]+ (if a chop is allowed and its
// bury needs no announcement). The other three are plain v10.
//
//   dart run tool/ml/choice_duel.dart <steal> <chop1> <chop2> <chop3> <chop4> <games> <seed>
//   dart run tool/ml/choice_duel.dart v10 <games> <seed>        (control)
import 'dart:io';

import 'package:sheephead_engine/sheephead_engine.dart';

const _jd = Card(Suit.diamonds, Rank.jack);
const _top = [
  Card(Suit.clubs, Rank.queen),
  Card(Suit.diamonds, Rank.seven),
  Card(Suit.spades, Rank.queen),
];

final _trump = TrumpEvaluator(GameConfig.spitzer4().trumpOrder);

int _count(Card c) {
  if (c == _jd) return -1;
  if (_trump.isTrump(c)) {
    return 5 + (c == _top[0] ? 4 : (_top.contains(c) ? 2 : 0));
  }
  return c.rank == Rank.ace || c.rank == Rank.ten ? 1 : 0;
}

int _sum(Iterable<Card> cards) => cards.fold(0, (s, c) => s + _count(c));

class _Counted implements ISheepheadAi {
  _Counted(this._base, this._steal, this._chop);
  final ISheepheadAi _base;
  final int _steal;
  final List<int> _chop;

  @override
  CommandDto decidePick(PlayerViewDto v) => _base.decidePick(v);

  @override
  // A negative steal threshold keeps v10's own steal.
  CommandDto declareSteal(PlayerViewDto v) => _steal < 0
      ? _base.declareSteal(v)
      : _sum(v.hand) >= _steal
      ? StealCommandDto(v.id)
      : DeclineStealCommandDto(v.id);

  @override
  CommandDto decideBury(PlayerViewDto v) {
    final base = _base.decideBury(v) as BuryCommandDto;
    // Negative chop thresholds keep v10's own chop.
    if (_chop.first < 0) return base;
    final phase = v.phase as BuryPhaseViewDto;
    if (!phase.isChopAllowed) return base;
    if (base.cards.any(phase.announcedBuryCards.contains)) return base;
    final kept = v.hand.where((c) => !base.cards.contains(c));
    // Seat in the pick order: how many passed before the picker.
    final seat = v.opponents.where((o) => o.isPassed).length;
    return BuryCommandDto(
      playerId: v.id,
      cards: base.cards,
      chop: _sum(kept) >= _chop[seat.clamp(0, 3)],
    );
  }

  @override
  CommandDto decidePlay(PlayerViewDto v) => _base.decidePlay(v);
}

class _Factory implements IAiFactory {
  _Factory(this._steal, this._chop);
  final int? _steal;
  final List<int> _chop;
  static const _base = AiFactory();

  @override
  ISheepheadAi createAi(AiKind kind, GameConfig c, {required int seed}) {
    final base = _base.createAi(AiKind.rules, c, seed: seed);
    final steal = _steal;
    if (kind != AiKind.random || steal == null) return base;
    return _Counted(base, steal, _chop);
  }

  @override
  IGameObserver createPlayer(IGameSession s, PlayerId id, ISheepheadAi ai) =>
      _base.createPlayer(s, id, ai);
  @override
  IAdvisor createAdvisor(GameConfig c) => _base.createAdvisor(c);

  @override
  IEqualCards createEqualCards(GameConfig c) => _base.createEqualCards(c);
}

void main(List<String> a) {
  final control = a[0] == 'v10';
  final steal = control ? null : int.parse(a[0]);
  final chop = control
      ? const <int>[]
      : [for (final x in a.sublist(1, 5)) int.parse(x)];
  final rest = control ? a.sublist(1) : a.sublist(5);
  final r = SimulationRunner(const EngineFactory(), _Factory(steal, chop)).run(
    SimulationRequestDto(
      config: GameConfig.spitzer4(),
      seats: const [AiKind.random, AiKind.rules, AiKind.rules, AiKind.rules],
      games: int.parse(rest[0]),
      seed: int.parse(rest[1]),
    ),
  );
  final c = r.standings.firstWhere((s) => s.kind == AiKind.random);
  stdout.writeln((c.totalPoints / c.seatsPlayed).toStringAsFixed(3));
}
