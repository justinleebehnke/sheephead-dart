// Scratch: labels pick-or-pass decisions for fitting a weight-based pick
// rule. For each seed and each seat that gets to decide (everyone before it
// passed), the real engine plays the hand twice with v9.1 everywhere else:
// once with the seat picking, once passing, v9.1 playing on for it after.
// One CSV line per decision:
//   seed,seat,position,cards,aiPick,pickPoints,passPoints
// position 0 = left of the dealer ... 3 = dealer; cards are "suit:rank"
// names joined by spaces.
//
//   dart run tool/ml/pick_label.dart <first seed> <count> [weights] > labels.csv
//
// With a weights file (pick_duel.dart's format), every seat picks by that
// count instead of v9.1's pick rule (everything else stays v9.1), so the
// labels are for a table where everyone counts. aiPick is then the count's
// choice.
import 'dart:io';

import 'package:sheephead_engine/sheephead_engine.dart';

import 'v11_rules.dart';

const _order = [
  Card(Suit.clubs, Rank.queen), Card(Suit.diamonds, Rank.seven), //
  Card(Suit.spades, Rank.queen), Card(Suit.hearts, Rank.queen),
  Card(Suit.diamonds, Rank.queen), Card(Suit.clubs, Rank.jack),
  Card(Suit.spades, Rank.jack), Card(Suit.hearts, Rank.jack),
  Card(Suit.diamonds, Rank.jack), Card(Suit.diamonds, Rank.ace),
  Card(Suit.diamonds, Rank.ten), Card(Suit.diamonds, Rank.king),
  Card(Suit.diamonds, Rank.nine), Card(Suit.diamonds, Rank.eight),
  Card(Suit.clubs, Rank.ace), Card(Suit.clubs, Rank.ten),
  Card(Suit.clubs, Rank.king), Card(Suit.clubs, Rank.nine),
  Card(Suit.spades, Rank.ace), Card(Suit.spades, Rank.ten),
  Card(Suit.spades, Rank.king), Card(Suit.spades, Rank.nine),
  Card(Suit.hearts, Rank.ace), Card(Suit.hearts, Rank.ten),
  Card(Suit.hearts, Rank.king), Card(Suit.hearts, Rank.nine),
];

class _CountPick implements ISheepheadAi {
  _CountPick(this._base, this._w, this._t, this._jd);
  final ISheepheadAi _base;
  final Map<Card, int> _w;
  final List<int> _t;
  final List<int> _jd;

  @override
  CommandDto decidePick(PlayerViewDto view) {
    final position = view.opponents.where((o) => o.isPassed).length;
    final score =
        view.hand.fold(0, (s, c) => s + (_w[c] ?? 0)) +
        (view.hand.contains(const Card(Suit.diamonds, Rank.jack))
            ? _jd[position]
            : 0);
    return score >= _t[position]
        ? PickCommandDto(view.id)
        : PassCommandDto(view.id);
  }

  @override
  CommandDto decideBury(PlayerViewDto view) => _base.decideBury(view);
  @override
  CommandDto declareSteal(PlayerViewDto view) => _base.declareSteal(view);
  @override
  CommandDto decidePlay(PlayerViewDto view) => _base.decidePlay(view);
}

class _CountFactory implements IAiFactory {
  _CountFactory(this._w, this._t, this._jd);
  final Map<Card, int> _w;
  final List<int> _t;
  final List<int> _jd;
  static const _base = AiFactory();

  @override
  ISheepheadAi createAi(AiKind kind, GameConfig c, {required int seed}) =>
      _CountPick(v11(_base.createAi(kind, c, seed: seed)), _w, _t, _jd);
  @override
  IGameObserver createPlayer(IGameSession s, PlayerId id, ISheepheadAi ai) =>
      _base.createPlayer(s, id, ai);
  @override
  IAdvisor createAdvisor(GameConfig c) => _base.createAdvisor(c);

  @override
  IEqualCards createEqualCards(GameConfig c) => _base.createEqualCards(c);
}

/// v10 (which picks by the count) with the environment's steal and chop.
class _V11Factory implements IAiFactory {
  static const _base = AiFactory();
  @override
  ISheepheadAi createAi(AiKind kind, GameConfig c, {required int seed}) =>
      v11(_base.createAi(kind, c, seed: seed));
  @override
  IGameObserver createPlayer(IGameSession s, PlayerId id, ISheepheadAi ai) =>
      _base.createPlayer(s, id, ai);
  @override
  IAdvisor createAdvisor(GameConfig c) => _base.createAdvisor(c);

  @override
  IEqualCards createEqualCards(GameConfig c) => _base.createEqualCards(c);
}

IAiFactory _factory(List<String> args) {
  if (args.length < 3) return _V11Factory();
  final lines = File(args[2]).readAsLinesSync();
  List<int> ints(String l) =>
      l.trim().split(RegExp(r'\s+')).map(int.parse).toList();
  final w = ints(lines[0]);
  return _CountFactory(
    {for (final (i, c) in _order.indexed) c: w[i]},
    ints(lines[1]),
    lines.length > 2 && lines[2].trim().isNotEmpty
        ? ints(lines[2])
        : const [0, 0, 0, 0],
  );
}

void main(List<String> args) {
  final first = int.parse(args[0]);
  final count = int.parse(args[1]);
  final config = GameConfig.daily();
  const engines = EngineFactory();
  final replayer = EngineHandReplayer(engines, _factory(args));
  final out = stdout;
  for (var seed = first; seed < first + count; seed++) {
    final session = engines.createSession(config, engines.createShuffler(seed));
    final views = [
      for (var s = 0; s < config.seatCount; s++) session.viewFor(PlayerId(s)),
    ];
    final dealer = views.indexWhere((v) => v.isIDealer);
    for (var seat = 0; seat < config.seatCount; seat++) {
      final pick = replayer.replay(config, seed, seat, [
        PickCommandDto(PlayerId(seat)),
      ], switchAt: 1);
      final first = pick.decisions.firstOrNull;
      if (first == null || !first.options.any((o) => o is PickCommandDto)) {
        continue; // someone before this seat picked
      }
      final pass = replayer.replay(config, seed, seat, [
        PassCommandDto(PlayerId(seat)),
      ], switchAt: 1);
      final position = (seat - dealer - 1) % config.seatCount;
      final cards = views[seat].hand
          .map((c) => '${c.suit.name}:${c.rank.name}')
          .join(' ');
      final aiPick = first.aiChoice is PickCommandDto ? 1 : 0;
      out.writeln(
        '$seed,$seat,$position,$cards,$aiPick,${pick.points},${pass.points}',
      );
    }
  }
}
