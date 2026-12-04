// Feasibility study (throwaway, untested): brute-force every line one
// player can take through a stand-alone hand against three v7 opponents.
//
// Only the watched seat's decisions branch: v7 is deterministic given the
// seed and what it has seen, so each line is replayed from scratch. For each
// seed it reports the best and worst score reachable, v7 in that seat,
// a random player (average of several), the number of lines, and the time.
//
//   dart run tool/daily_oracle.dart [seeds] [firstSeed] [randomRuns]
import 'dart:math';

import 'package:sheephead_engine/sheephead_engine.dart';

final _config = GameConfig.spitzer4(isRoundOfDoublesCutEnabled: false);

void main(List<String> args) {
  if (args.isNotEmpty && args[0] == 'explain') {
    for (final s in args[1].split(',')) {
      _explain(int.parse(s));
    }
    return;
  }
  final seeds = args.isNotEmpty ? int.parse(args[0]) : 20;
  final first = args.length > 1 ? int.parse(args[1]) : 1;
  final randomRuns = args.length > 2 ? int.parse(args[2]) : 30;
  print(
    'seed seat   lines  stuck    best   worst      v7  random  '
    'v7 rank   secs',
  );
  final spreads = <int>[], gaps = <int>[], times = <double>[];
  final allLines = <int>[];
  for (var s = first; s < first + seeds; s++) {
    final seat = PlayerId(s % 4);
    final watch = Stopwatch()..start();
    final scores = <int>[];
    var stuck = 0;
    var path = <int>[];
    while (true) {
      final run = _play(s, seat, _Scripted(path));
      if (run.points == null) {
        stuck++;
      } else {
        scores.add(run.points!);
      }
      final counts = run.choices;
      // Next line: the deepest decision with an option left, odometer style.
      var d = counts.length - 1;
      final taken = [
        for (var i = 0; i < counts.length; i++) i < path.length ? path[i] : 0,
      ];
      while (d >= 0 && taken[d] >= counts[d] - 1) {
        d--;
      }
      if (d < 0) break;
      path = [...taken.sublist(0, d), taken[d] + 1];
    }
    watch.stop();
    final v7 = _play(s, seat, null).points ?? 0;
    var randomTotal = 0;
    for (var r = 0; r < randomRuns; r++) {
      randomTotal += _play(s, seat, _Random(Random(s * 1000 + r))).points ?? 0;
    }
    final best = scores.reduce(max), worst = scores.reduce(min);
    final above = scores.where((x) => x > v7).length;
    spreads.add(best - worst);
    gaps.add(best - v7);
    times.add(watch.elapsedMilliseconds / 1000);
    allLines.add(scores.length);
    print(
      '${'$s'.padLeft(4)} ${'${seat.value}'.padLeft(4)} '
      '${'${scores.length}'.padLeft(7)} ${'$stuck'.padLeft(6)} '
      '${'$best'.padLeft(7)} ${'$worst'.padLeft(7)} ${'$v7'.padLeft(7)} '
      '${(randomTotal / randomRuns).toStringAsFixed(1).padLeft(7)}  '
      '${(100 * above / scores.length).toStringAsFixed(1).padLeft(5)}% '
      '${(watch.elapsedMilliseconds / 1000).toStringAsFixed(1).padLeft(6)}',
    );
  }
  allLines.sort();
  times.sort();
  double mean(List<num> xs) => xs.fold<num>(0, (a, b) => a + b) / xs.length;
  print(
    '\nlines: median ${allLines[allLines.length ~/ 2]}, max ${allLines.last}'
    '\nsecs: median ${times[times.length ~/ 2]}, max ${times.last}'
    '\nmean spread best-worst ${mean(spreads).toStringAsFixed(1)}, '
    'mean best-v7 ${mean(gaps).toStringAsFixed(1)}',
  );
}

class _Run {
  int? points;
  final choices = <int>[];
}

/// Chooses the watched seat's options by index from [path]; past its end,
/// what [follow] would play (option 0 without one). Records how many options
/// each decision had, the index taken, and, when [log] is on, the decision.
class _Scripted implements ISheepheadAi {
  _Scripted(this.path, {this.follow, this.log = false});
  final List<int> path;
  final ISheepheadAi? follow;
  final bool log;
  late _Run run;
  final taken = <int>[];
  final lines = <String>[];
  PlayerViewDto? _view;
  CommandDto Function(PlayerViewDto)? _ask;

  CommandDto _choose(List<CommandDto> options) {
    final i = run.choices.length;
    run.choices.add(options.length);
    var k = 0;
    if (i < path.length) {
      k = path[i];
    } else if (follow != null) {
      final want = _ask!(_view!);
      k = options.indexWhere((o) => _same(o, want));
      if (k < 0) k = 0;
    }
    taken.add(k);
    if (log) lines.add('${_describe(_view!)}  ->  ${_name(options[k])}');
    return options[k];
  }

  void _at(PlayerViewDto v, CommandDto Function(PlayerViewDto) ask) {
    _view = v;
    _ask = ask;
  }

  @override
  CommandDto decidePick(PlayerViewDto v) {
    _at(v, (v) => follow!.decidePick(v));
    return _choose([PickCommandDto(v.id), PassCommandDto(v.id)]);
  }

  @override
  CommandDto declareSteal(PlayerViewDto v) {
    _at(v, (v) => follow!.declareSteal(v));
    return _choose([DeclineStealCommandDto(v.id), StealCommandDto(v.id)]);
  }

  @override
  CommandDto decideBury(PlayerViewDto v) {
    _at(v, (v) => follow!.decideBury(v));
    return _choose(_buries(v));
  }

  @override
  CommandDto decidePlay(PlayerViewDto v) {
    _at(v, (v) => follow!.decidePlay(v));
    return _choose([
      for (final c in (v.phase as TrickPlayPhaseViewDto).legalCards)
        PlayCardCommandDto(playerId: v.id, card: c),
    ]);
  }
}

bool _same(CommandDto a, CommandDto b) => switch ((a, b)) {
  (PlayCardCommandDto(card: final x), PlayCardCommandDto(card: final y)) =>
    x == y,
  (
    BuryCommandDto(cards: final x, chop: final p),
    BuryCommandDto(cards: final y, chop: final q),
  ) =>
    p == q && x.toSet().containsAll(y) && y.toSet().containsAll(x),
  _ => a.runtimeType == b.runtimeType,
};

const _ranks = {
  Rank.ace: 'A',
  Rank.ten: '10',
  Rank.king: 'K',
  Rank.queen: 'Q',
  Rank.jack: 'J',
  Rank.nine: '9',
  Rank.eight: '8',
  Rank.seven: '7',
};
const _suits = {
  Suit.clubs: '♣',
  Suit.spades: '♠',
  Suit.hearts: '♥',
  Suit.diamonds: '♦',
};
String _card(Card c) => '${_ranks[c.rank]}${_suits[c.suit]}';
String _cards(Iterable<Card> cs) => cs.map(_card).join(' ');

String _name(CommandDto c) => switch (c) {
  PickCommandDto() => 'PICK',
  PassCommandDto() => 'PASS',
  StealCommandDto() => 'STEAL',
  DeclineStealCommandDto() => 'decline steal',
  BuryCommandDto(:final cards, :final chop) =>
    'bury ${_cards(cards)}${chop ? ' (alone)' : ''}',
  PlayCardCommandDto(:final card) => 'play ${_card(card)}',
};

String _seatOf(PlayerViewDto v, PlayerId id) =>
    id == v.id ? 'me' : v.opponents.firstWhere((o) => o.id == id).seat.name;

String _describe(PlayerViewDto v) {
  final role = v.isIPicker
      ? 'picker'
      : v.isIPartner
      ? 'partner'
      : '';
  final picker = v.opponents.where((o) => o.isPicker).firstOrNull;
  final who = picker == null ? '' : ' picker=${picker.seat.name}';
  final phase = switch (v.phase) {
    PickPhaseViewDto() =>
      'pick (${v.opponents.where((o) => o.isPassed).length} passed)',
    BuryPhaseViewDto() => 'bury',
    StealPhaseViewDto() => 'steal?',
    TrickPlayPhaseViewDto(:final trick, :final history) =>
      'trick ${history.length + 1}: '
          '${trick.isEmpty ? 'I lead' : trick.map((p) => '${_seatOf(v, p.playerId)} ${_card(p.card)}').join(', ')}',
    _ => '${v.phase.runtimeType}',
  };
  return '[$role$who] hand ${_cards(v.hand)} | $phase';
}

List<CommandDto> _buries(PlayerViewDto v) {
  final phase = v.phase as BuryPhaseViewDto;
  final hand = v.hand;
  return [
    for (var a = 0; a < hand.length; a++)
      for (var b = a + 1; b < hand.length; b++)
        if (phase.announcedBuryCards.contains(hand[a]) ||
            phase.announcedBuryCards.contains(hand[b]))
          BuryCommandDto(playerId: v.id, cards: [hand[a], hand[b]], chop: true)
        else ...[
          BuryCommandDto(
            playerId: v.id,
            cards: [hand[a], hand[b]],
            chop: false,
          ),
          if (phase.isChopAllowed)
            BuryCommandDto(
              playerId: v.id,
              cards: [hand[a], hand[b]],
              chop: true,
            ),
        ],
  ];
}

/// Every choice at random.
class _Random implements ISheepheadAi {
  _Random(this._r);
  final Random _r;
  late _Run run;
  T _any<T>(List<T> xs) => xs[_r.nextInt(xs.length)];
  @override
  CommandDto decidePick(PlayerViewDto v) =>
      _any([PickCommandDto(v.id), PassCommandDto(v.id)]);
  @override
  CommandDto declareSteal(PlayerViewDto v) =>
      _any([DeclineStealCommandDto(v.id), StealCommandDto(v.id)]);
  @override
  CommandDto decideBury(PlayerViewDto v) => _any(_buries(v));
  @override
  CommandDto decidePlay(PlayerViewDto v) => PlayCardCommandDto(
    playerId: v.id,
    card: _any((v.phase as TrickPlayPhaseViewDto).legalCards),
  );
}

class _Driver implements IGameObserver {
  _Driver(this._session, this._seat, this._players, this._run);
  final IGameSession _session;
  final PlayerId _seat;
  final List<IGameObserver> _players;
  final _Run _run;
  bool done = false;

  @override
  void onChanged() {
    if (done) return;
    final v = _session.viewFor(_seat);
    switch (v.phase) {
      case HandResultPhaseViewDto(:final results):
        done = true;
        _run.points = results.firstWhere((r) => r.id == _seat).handPoints;
        return;
      case AllPassPhaseViewDto() || GameResultPhaseViewDto():
        done = true;
        _run.points = 0;
        return;
      default:
    }
    for (final p in _players) {
      if (done) return;
      p.onChanged();
    }
  }
}

/// One stand-alone hand; [watched] plays the seat, or v7 when null.
_Run _play(int seed, PlayerId seat, ISheepheadAi? watched) {
  const engines = EngineFactory();
  const ais = AiFactory();
  final session = engines.createSession(_config, engines.createShuffler(seed));
  final run = _Run();
  if (watched case final _Scripted s) s.run = run;
  if (watched case final _Random r) r.run = run;
  final players = [
    for (var i = 0; i < 4; i++)
      ais.createPlayer(
        session,
        PlayerId(i),
        PlayerId(i) == seat && watched != null
            ? watched
            : ais.createAi(AiKind.rules, _config, seed: seed * 4 + i),
      ),
  ];
  final driver = _Driver(session, seat, players, run);
  session.addObserver(driver);
  driver.onChanged();
  if (!driver.done) run.points = null; // a rejected command left it stuck
  return run;
}

ISheepheadAi _v7(int seed, PlayerId seat) => const AiFactory().createAi(
  AiKind.rules,
  _config,
  seed: seed * 4 + seat.value,
);

/// For one seed: v7's line, the best line that stays with v7 longest, and
/// what changing only the first decision they differ on would have scored.
void _explain(int seed) {
  final seat = PlayerId(seed % 4);
  _Scripted line(List<int> path, {bool log = false}) =>
      _Scripted(path, follow: _v7(seed, seat), log: log);
  final v7 = line([], log: true);
  final v7Points = _play(seed, seat, v7).points;
  final v7Path = v7.taken;

  var bestScore = -1 << 30;
  var bestPath = <int>[];
  var bestShared = -1;
  var path = <int>[];
  while (true) {
    final s = _Scripted(path);
    final run = _play(seed, seat, s);
    final taken = s.taken;
    final points = run.points;
    if (points != null) {
      var shared = 0;
      while (shared < taken.length &&
          shared < v7Path.length &&
          taken[shared] == v7Path[shared]) {
        shared++;
      }
      if (points > bestScore || (points == bestScore && shared > bestShared)) {
        bestScore = points;
        bestPath = taken;
        bestShared = shared;
      }
    }
    final counts = run.choices;
    var d = counts.length - 1;
    while (d >= 0 && taken[d] >= counts[d] - 1) {
      d--;
    }
    if (d < 0) break;
    path = [...taken.sublist(0, d), taken[d] + 1];
  }
  final best = _Scripted(bestPath, log: true);
  _play(seed, seat, best);
  final d = bestShared;
  final swap = _play(seed, seat, line([...v7Path.take(d), bestPath[d]]));

  print(
    '\n=== seed $seed, seat ${seat.value}: v7 $v7Points, best $bestScore, '
    'ai with only decision ${d + 1} changed: ${swap.points} ===',
  );
  for (var i = 0; i < v7.lines.length || i < best.lines.length; i++) {
    final mark = i == d ? '>>' : '  ';
    if (i < d) {
      print('$mark ${i + 1}. ${v7.lines[i]}');
    } else {
      if (i < v7.lines.length) print('$mark ${i + 1}. ai:   ${v7.lines[i]}');
      if (i < best.lines.length) {
        print('$mark ${i + 1}. best: ${best.lines[i]}');
      }
    }
  }
}
