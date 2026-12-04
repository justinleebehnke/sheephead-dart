// Experiment (throwaway, untested): how often does the rules AI pass up a
// pick or a steal it would have won?
//
// Each deal is played as one hand, twice, from the same seed: once with the
// observed seat forced to pick or steal whenever it may, once with it
// playing normally. Every other seat is the rules AI in both. At each
// forced moment we note what the rules AI would have done.
//
//   dart run tool/eager_pick.dart [deals] [seed]
import 'package:sheephead_engine/sheephead_engine.dart';

void main(List<String> args) {
  final deals = args.isNotEmpty ? int.parse(args[0]) : 40000;
  final seed = args.length > 1 ? int.parse(args[1]) : 1;
  final config = GameConfig.spitzer4();
  final rows = <_Row>[];
  for (var deal = 0; deal < deals; deal++) {
    final observed = PlayerId(deal % 4);
    final eager = _playOneHand(config, seed + deal, observed, force: true);
    final moment = eager.moment;
    if (moment == null) continue;
    final normal = _playOneHand(config, seed + deal, observed, force: false);
    rows.add(
      _Row(
        moment,
        eager.points!,
        normal.points ?? 0,
        eager.sideWon,
        eager.wasRobbed,
      ),
    );
  }
  _report(rows, deals);
}

/// What the observed seat faced.
class _Moment {
  _Moment({
    required this.isSteal,
    required this.wouldTake,
    required this.trumps,
    required this.highTrumps,
    required this.position,
  });
  final bool isSteal;
  final bool wouldTake;
  final int trumps;
  final int highTrumps;

  /// For a pick, how many passed before it (0 = first to choose).
  final int position;
}

class _Hand {
  _Moment? moment;
  int? points;
  bool sideWon = false;
  bool wasRobbed = false;
}

class _Row {
  _Row(this.moment, this.eager, this.normal, this.sideWon, this.wasRobbed);
  final _Moment moment;
  final int eager;
  final int normal;
  final bool sideWon;
  final bool wasRobbed;
}

bool _isTrump(Card c) =>
    c.suit == Suit.diamonds || c.rank == Rank.queen || c.rank == Rank.jack;

bool _isHigh(Card c) =>
    c == const Card(Suit.clubs, Rank.queen) ||
    c == const Card(Suit.diamonds, Rank.seven) ||
    c == const Card(Suit.spades, Rank.queen);

/// Asks the rules AI, notes what it would do, and, when [force], picks or
/// steals regardless.
class _Watched implements ISheepheadAi {
  _Watched(this._inner, this._id, this._hand, {required this.force});
  final ISheepheadAi _inner;
  final PlayerId _id;
  final _Hand _hand;
  final bool force;

  _Moment _note(PlayerViewDto v, CommandDto would, {required bool isSteal}) =>
      _Moment(
        isSteal: isSteal,
        wouldTake: would is PickCommandDto || would is StealCommandDto,
        trumps: v.hand.where(_isTrump).length,
        highTrumps: v.hand.where(_isHigh).length,
        position: v.opponents.where((o) => o.isPassed).length,
      );

  @override
  CommandDto decidePick(PlayerViewDto v) {
    final would = _inner.decidePick(v);
    _hand.moment ??= _note(v, would, isSteal: false);
    return force ? PickCommandDto(_id) : would;
  }

  @override
  CommandDto declareSteal(PlayerViewDto v) {
    final would = _inner.declareSteal(v);
    _hand.moment ??= _note(v, would, isSteal: true);
    return force ? StealCommandDto(_id) : would;
  }

  @override
  CommandDto decideBury(PlayerViewDto v) => _inner.decideBury(v);

  @override
  CommandDto decidePlay(PlayerViewDto v) => _inner.decidePlay(v);
}

/// Seats the four players and stops the table once the first hand is over.
class _Driver implements IGameObserver {
  _Driver(this._session, this._observed, this._players, this._hand);
  final IGameSession _session;
  final PlayerId _observed;
  final List<IGameObserver> _players;
  final _Hand _hand;
  bool _done = false;

  @override
  void onChanged() {
    if (_done) return;
    final v = _session.viewFor(_observed);
    switch (v.phase) {
      case HandResultPhaseViewDto(:final results, :final pickingSideCardPoints):
        _done = true;
        _hand.points = results.firstWhere((r) => r.id == _observed).handPoints;
        _hand.sideWon = pickingSideCardPoints * 2 > 120;
        _hand.wasRobbed = v.isIRobbed;
        return;
      case AllPassPhaseViewDto() || GameResultPhaseViewDto():
        _done = true;
        _hand.points = 0;
        return;
      default:
    }
    for (final p in _players) {
      if (_done) return;
      p.onChanged();
    }
  }
}

_Hand _playOneHand(
  GameConfig config,
  int seed,
  PlayerId observed, {
  required bool force,
}) {
  const engines = EngineFactory();
  const ais = AiFactory();
  final session = engines.createSession(config, engines.createShuffler(seed));
  final hand = _Hand();
  final players = [
    for (var seat = 0; seat < 4; seat++)
      ais.createPlayer(session, PlayerId(seat), () {
        final ai = ais.createAi(AiKind.rules, config, seed: seed * 4 + seat);
        return PlayerId(seat) == observed
            ? _Watched(ai, observed, hand, force: force)
            : ai;
      }()),
  ];
  final driver = _Driver(session, observed, players, hand);
  session.addObserver(driver);
  driver.onChanged();
  return hand;
}

void _report(List<_Row> rows, int deals) {
  String pct(int n, int of) =>
      of == 0 ? '   -' : '${(100 * n / of).toStringAsFixed(1).padLeft(5)}%';
  String avg(num total, int of) =>
      of == 0 ? '    -' : (total / of).toStringAsFixed(3).padLeft(6);

  void table(String title, Iterable<_Row> rs) {
    final list = rs.toList();
    final declared = list.where((r) => !r.wasRobbed).toList();
    final won = declared.where((r) => r.sideWon).length;
    final ahead = list.where((r) => r.eager > 0).length;
    final eagerPts = list.fold<int>(0, (s, r) => s + r.eager);
    final normalPts = list.fold<int>(0, (s, r) => s + r.normal);
    final better = list.where((r) => r.eager > r.normal).length;
    print(
      '${title.padRight(30)} n=${list.length.toString().padLeft(6)}  '
      'side won ${pct(won, declared.length)}  net+ ${pct(ahead, list.length)}  '
      'forced ${avg(eagerPts, list.length)}  as AI ${avg(normalPts, list.length)}  '
      'gain ${avg(eagerPts - normalPts, list.length)}  '
      'forced better ${pct(better, list.length)}',
    );
  }

  print('Deals: $deals   moments: ${rows.length}\n');
  for (final isSteal in [false, true]) {
    final kind = isSteal ? 'steal' : 'pick';
    print('=== ${kind.toUpperCase()} ===');
    final mine = rows.where((r) => r.moment.isSteal == isSteal);
    table('AI would take', mine.where((r) => r.moment.wouldTake));
    table('AI would pass/decline', mine.where((r) => !r.moment.wouldTake));
    print('-- AI would pass/decline, by trumps held --');
    for (var t = 0; t <= 6; t++) {
      table(
        '  $t trumps',
        mine.where((r) => !r.moment.wouldTake && r.moment.trumps == t),
      );
    }
    print('-- AI would pass/decline, by trumps / top-3 trumps --');
    for (var t = 2; t <= 6; t++) {
      for (var h = 0; h <= 3; h++) {
        final cell = mine.where(
          (r) =>
              !r.moment.wouldTake &&
              r.moment.trumps == t &&
              r.moment.highTrumps == h,
        );
        if (cell.length >= 50) table('  $t trumps, $h top', cell);
      }
    }
    if (!isSteal) {
      print('-- AI would pass, by position (passes before) --');
      for (var p = 0; p <= 3; p++) {
        table(
          '  position $p',
          mine.where((r) => !r.moment.wouldTake && r.moment.position == p),
        );
      }
    }
    print('');
  }
}
