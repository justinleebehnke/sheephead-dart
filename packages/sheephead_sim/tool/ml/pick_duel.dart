// Scratch duel for weight-based picking: one seat is v9.1 except that it
// picks by a weight table; the other three are plain v9.1. Seats rotate
// every game. Prints the candidate's average points per game, and how
// often its pick differed from what v9.1 would have done.
//
//   dart run tool/ml/pick_duel.dart <weights file | v9> <games> <seed>
//
// The weights file has two lines: 26 whole numbers in the order
//   Q♣ 7♦ Q♠ Q♥ Q♦ J♣ J♠ J♥ J♦ A♦ 10♦ K♦ 9♦ 8♦
//   A♣ 10♣ K♣ 9♣ A♠ 10♠ K♠ 9♠ A♥ 10♥ K♥ 9♥
// then 4 thresholds: first to pick, second, third, dealer. A seat picks
// when its cards add up to at least its threshold.
import 'dart:io';

import 'package:sheephead_engine/sheephead_engine.dart';

import 'v11_rules.dart';

const _order = [
  Card(Suit.clubs, Rank.queen),
  Card(Suit.diamonds, Rank.seven),
  Card(Suit.spades, Rank.queen),
  Card(Suit.hearts, Rank.queen),
  Card(Suit.diamonds, Rank.queen),
  Card(Suit.clubs, Rank.jack),
  Card(Suit.spades, Rank.jack),
  Card(Suit.hearts, Rank.jack),
  Card(Suit.diamonds, Rank.jack),
  Card(Suit.diamonds, Rank.ace),
  Card(Suit.diamonds, Rank.ten),
  Card(Suit.diamonds, Rank.king),
  Card(Suit.diamonds, Rank.nine),
  Card(Suit.diamonds, Rank.eight),
  Card(Suit.clubs, Rank.ace),
  Card(Suit.clubs, Rank.ten),
  Card(Suit.clubs, Rank.king),
  Card(Suit.clubs, Rank.nine),
  Card(Suit.spades, Rank.ace),
  Card(Suit.spades, Rank.ten),
  Card(Suit.spades, Rank.king),
  Card(Suit.spades, Rank.nine),
  Card(Suit.hearts, Rank.ace),
  Card(Suit.hearts, Rank.ten),
  Card(Suit.hearts, Rank.king),
  Card(Suit.hearts, Rank.nine),
];

var _asked = 0;
var _differed = 0;

class _WeightPick implements ISheepheadAi {
  _WeightPick(this._base, this._weights, this._thresholds, this._jd);
  final ISheepheadAi _base;
  final Map<Card, int> _weights;
  final List<int> _thresholds;

  /// Added to the count when holding the J♦, by seat.
  final List<int> _jd;

  @override
  CommandDto decidePick(PlayerViewDto view) {
    final position = view.opponents.where((o) => o.isPassed).length;
    final score =
        view.hand.fold(0, (s, c) => s + (_weights[c] ?? 0)) +
        (view.hand.contains(const Card(Suit.diamonds, Rank.jack))
            ? _jd[position]
            : 0);
    final pick = score >= _thresholds[position];
    final base = _base.decidePick(view);
    _asked++;
    if (pick != (base is PickCommandDto)) _differed++;
    return pick ? PickCommandDto(view.id) : PassCommandDto(view.id);
  }

  @override
  CommandDto decideBury(PlayerViewDto view) => _base.decideBury(view);
  @override
  CommandDto declareSteal(PlayerViewDto view) => _base.declareSteal(view);
  @override
  CommandDto decidePlay(PlayerViewDto view) => _base.decidePlay(view);
}

class _Factory implements IAiFactory {
  _Factory(this._weights, this._thresholds, this._jd);
  final Map<Card, int>? _weights;
  final List<int> _thresholds;
  final List<int> _jd;
  static const _base = AiFactory();

  @override
  ISheepheadAi createAi(AiKind kind, GameConfig c, {required int seed}) {
    // With STEAL/CHOP set, every seat plays v11's steal and chop.
    final base = v11(_base.createAi(AiKind.rules, c, seed: seed));
    final weights = _weights;
    if (kind != AiKind.random || weights == null) return base;
    return _WeightPick(base, weights, _thresholds, _jd);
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
  Map<Card, int>? weights;
  var thresholds = const <int>[];
  var jd = const [0, 0, 0, 0];
  if (a[0] != 'v9') {
    final lines = File(a[0]).readAsLinesSync();
    final w = lines[0].trim().split(RegExp(r'\s+')).map(int.parse).toList();
    weights = {for (final (i, c) in _order.indexed) c: w[i]};
    thresholds = lines[1].trim().split(RegExp(r'\s+')).map(int.parse).toList();
    // Optional third line: the J♦ adjustment by seat.
    if (lines.length > 2 && lines[2].trim().isNotEmpty) {
      jd = lines[2].trim().split(RegExp(r'\s+')).map(int.parse).toList();
    }
  }
  final r =
      SimulationRunner(
        const EngineFactory(),
        _Factory(weights, thresholds, jd),
      ).run(
        SimulationRequestDto(
          config: GameConfig.spitzer4(),
          seats: const [
            AiKind.random,
            AiKind.rules,
            AiKind.rules,
            AiKind.rules,
          ],
          games: int.parse(a[1]),
          seed: int.parse(a[2]),
        ),
      );
  final c = r.standings.firstWhere((s) => s.kind == AiKind.random);
  stdout.writeln(
    '${(c.totalPoints / c.seatsPlayed).toStringAsFixed(3)} points per game; '
    'picks differed from v9.1 on $_differed of $_asked',
  );
}
