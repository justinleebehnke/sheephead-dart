// Scratch: fits a weight-based pick rule to pick_label.dart's CSV and
// scores it against v9.1's own picks on held-out deals.
//
//   dart run tool/ml/pick_fit.dart labels.csv [more.csv ...]
//
// Every deal was played both ways, so a rule's value on a deal is exact:
// the pick points if it picks, the pass points if not. Seeds ending in 0
// or 5 are held out for testing; everything is fitted on the rest.
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

const _suits = ['clubs', 'spades', 'hearts', 'diamonds'];
const _ranks = [
  'seven',
  'eight',
  'nine',
  'ten',
  'jack',
  'queen',
  'king',
  'ace',
];
const _suitMark = ['♣', '♠', '♥', '♦'];
const _rankMark = ['7', '8', '9', '10', 'J', 'Q', 'K', 'A'];

int _index(String card) {
  final [suit, rank] = card.split(':');
  return _suits.indexOf(suit) * 8 + _ranks.indexOf(rank);
}

String _name(int i) => '${_rankMark[i % 8]}${_suitMark[i ~/ 8]}';

/// The deck, best trump first, then the fail cards.
final _order = [
  for (final c in [
    'clubs:queen', 'diamonds:seven', 'spades:queen', 'hearts:queen', //
    'diamonds:queen', 'clubs:jack', 'spades:jack', 'hearts:jack',
    'diamonds:jack', 'diamonds:ace', 'diamonds:ten', 'diamonds:king',
    'diamonds:nine', 'diamonds:eight',
    'clubs:ace', 'clubs:ten', 'clubs:king', 'clubs:nine',
    'spades:ace', 'spades:ten', 'spades:king', 'spades:nine',
    'hearts:ace', 'hearts:ten', 'hearts:king', 'hearts:nine',
  ])
    _index(c),
];

/// Today's count: 3 for the top five trump, 2 for jacks, 1 for any other
/// trump or a fail ace.
int _count(int card) {
  final rank = _order.indexOf(card);
  if (rank < 5) return 3;
  if (rank < 9) return 2;
  if (rank < 14) return 1;
  return card % 8 == 7 ? 1 : 0;
}

class Data {
  final pos = <int>[];
  final cards = <int>[]; // 6 per row
  final gain = <int>[]; // pick points - pass points
  final ai = <int>[];
  final isTest = <bool>[];
  int get length => pos.length;
}

void main(List<String> files) {
  final d = Data();
  for (final f in files) {
    for (final line in File(f).readAsLinesSync()) {
      final p = line.split(',');
      if (p.length != 7) continue;
      final seed = int.parse(p[0]);
      d.pos.add(int.parse(p[2]));
      d.cards.addAll(p[3].split(' ').map(_index));
      d.ai.add(int.parse(p[4]));
      d.gain.add(int.parse(p[5]) - int.parse(p[6]));
      d.isTest.add(seed % 5 == 0);
    }
  }
  final n = d.length;
  final cards = Uint8List.fromList(d.cards);
  stdout.writeln('decisions: $n');

  // --- 1. Least squares: gain ~ seat + sum of card weights. Fail 9s are
  // the baseline (weight 0), which removes the "always six cards"
  // redundancy.
  final baseline = {
    for (final s in [0, 1, 2]) s * 8 + 2,
  }; // 9♣ 9♠ 9♥
  final feats = [
    for (final c in _order)
      if (!baseline.contains(c)) c,
  ];
  final k = 4 + feats.length;
  final col = {for (final (i, c) in feats.indexed) c: 4 + i};
  final ata = List.generate(k, (_) => Float64List(k));
  final aty = Float64List(k);
  for (var r = 0; r < n; r++) {
    if (d.isTest[r]) continue;
    final idx = [d.pos[r], for (var j = 0; j < 6; j++) ?col[cards[r * 6 + j]]];
    for (final a in idx) {
      aty[a] += d.gain[r];
      for (final b in idx) {
        ata[a][b] += 1;
      }
    }
  }
  for (var i = 0; i < k; i++) {
    ata[i][i] += 1e-3; // a touch of ridge for cards never seen
  }
  final w = _solve(ata, aty);
  final weight = Float64List(32);
  for (final (i, c) in feats.indexed) {
    weight[c] = w[4 + i];
  }
  final seatBias = [for (var s = 0; s < 4; s++) w[s]];

  stdout.writeln(
    '\n== Least-squares card values (points gained by picking; '
    'fail 9 = 0) ==',
  );
  for (final c in _order) {
    stdout.writeln('${_name(c).padLeft(4)}  ${weight[c].toStringAsFixed(2)}');
  }
  stdout.writeln(
    'seat (0 = left of dealer, 3 = dealer): '
    '${seatBias.map((b) => b.toStringAsFixed(2)).join('  ')}',
  );

  // --- 2. Scoring rules on held-out deals.
  double linear(int r) {
    var s = seatBias[d.pos[r]];
    for (var j = 0; j < 6; j++) {
      s += weight[cards[r * 6 + j]];
    }
    return s;
  }

  int scoreWith(List<int> table, int r) {
    var s = 0;
    for (var j = 0; j < 6; j++) {
      s += table[cards[r * 6 + j]];
    }
    return s;
  }

  // Today's count with the best threshold per seat (fitted on training).
  final countTable = [for (var c = 0; c < 32; c++) _count(c)];
  final countT = _bestThresholds(d, (r) => scoreWith(countTable, r), 0, 20);

  // Rounded weights: scale so the best card is 10, then tune integers and
  // thresholds directly on points won (training deals only).
  final scale = 10 / weight[_order.first];
  final intTable = [
    for (var c = 0; c < 32; c++) max(0, (weight[c] * scale).round()),
  ];
  var intT = _bestThresholds(d, (r) => scoreWith(intTable, r), 0, 80);
  var best = _value(d, (r) => scoreWith(intTable, r) >= intT[d.pos[r]], false);
  for (var round = 0; round < 4; round++) {
    var improved = false;
    for (final c in _order) {
      for (final step in [-1, 1]) {
        if (intTable[c] + step < 0) continue;
        intTable[c] += step;
        final t = _bestThresholds(d, (r) => scoreWith(intTable, r), 0, 80);
        final v = _value(
          d,
          (r) => scoreWith(intTable, r) >= t[d.pos[r]],
          false,
        );
        if (v > best + 1e-9) {
          best = v;
          intT = t;
          improved = true;
        } else {
          intTable[c] -= step;
        }
      }
    }
    stdout.writeln(
      'tuning round $round: train value ${best.toStringAsFixed(4)}',
    );
    if (!improved) break;
  }

  stdout.writeln('\n== Whole-number weights (tuned on points won) ==');
  for (final c in _order) {
    stdout.writeln('${_name(c).padLeft(4)}  ${intTable[c]}');
  }
  stdout.writeln('pick when the sum is at least, by seat: ${intT.join('  ')}');
  stdout.writeln(
    'today\'s count, best thresholds by seat: ${countT.join('  ')}',
  );

  stdout.writeln(
    '\n== Held-out deals: average points per decision, '
    'relative to always passing ==',
  );
  final rules = <String, bool Function(int)>{
    'v9.1 (shipped)': (r) => d.ai[r] == 1,
    'today\'s count, tuned thresholds': (r) =>
        scoreWith(countTable, r) >= countT[d.pos[r]],
    'least-squares weights (pick if > 0)': (r) => linear(r) > 0,
    'whole-number weights': (r) => scoreWith(intTable, r) >= intT[d.pos[r]],
    'hindsight ceiling': (r) => d.gain[r] > 0,
  };
  stdout.writeln(
    '${'rule'.padRight(38)} all    s0     s1     s2     dealer '
    ' pick%  agree-v9.1',
  );
  for (final MapEntry(:key, :value) in rules.entries) {
    final cells = [
      _value(d, value, true).toStringAsFixed(3),
      for (var s = 0; s < 4; s++)
        _value(d, value, true, seat: s).toStringAsFixed(3),
    ];
    var picks = 0, agree = 0, m = 0;
    for (var r = 0; r < n; r++) {
      if (!d.isTest[r]) continue;
      m++;
      if (value(r)) picks++;
      if (value(r) == (d.ai[r] == 1)) agree++;
    }
    stdout.writeln(
      '${key.padRight(38)} ${cells.map((c) => c.padLeft(6)).join(' ')}'
      '  ${(100 * picks / m).toStringAsFixed(1).padLeft(5)}'
      '  ${(100 * agree / m).toStringAsFixed(1).padLeft(5)}',
    );
  }
  // Standard error of the v9.1-vs-rule difference, for the headline rule.
  _pairedError(d, rules['v9.1 (shipped)']!, rules['whole-number weights']!);

  // Hand-written tables (26 numbers in _order, may be decimals), each with
  // thresholds tuned on training, scored on held-out deals.
  final extra = Platform.environment['TABLES'];
  if (extra == null) return;
  stdout.writeln('\n== Hand-written tables, held out ==');
  // Per-row facts the extra terms need.
  bool isTrump(int c) => c ~/ 8 == 3 || c % 8 == 4 || c % 8 == 5;
  final jd = _index('diamonds:jack');
  final top = {_order[0], _order[1], _order[2]};
  final trumps = Uint8List(n), hasJd = Uint8List(n), tops = Uint8List(n);
  for (var r = 0; r < n; r++) {
    for (var j = 0; j < 6; j++) {
      final c = cards[r * 6 + j];
      if (isTrump(c)) trumps[r]++;
      if (c == jd) hasJd[r] = 1;
      if (top.contains(c)) tops[r]++;
    }
  }
  for (final path in extra.split(',')) {
    final lines = File(path).readAsLinesSync();
    final nums = lines.first.trim().split(RegExp(r'\s+'));
    // Work in tenths so decimals like 0.5 stay exact.
    final table = List<int>.filled(32, 0);
    for (final (i, c) in _order.indexed) {
      table[c] = (double.parse(nums[i]) * 10).round();
    }
    // Extra terms, in table units: "jd a b c d" (J♦ by seat), "t4 x"
    // (4+ trump), "t5 x" (5+ trump), "pair x" (2+ of Q♣ 7♦ Q♠).
    final ex = <String, List<int>>{};
    for (final l in lines.skip(1)) {
      final p = l.trim().split(RegExp(r'\s+'));
      if (p.length < 2) continue;
      ex[p[0]] = [for (final v in p.skip(1)) (double.parse(v) * 10).round()];
    }
    int score(int r) {
      var s = scoreWith(table, r);
      if (ex['jd'] case final v? when hasJd[r] == 1) s += v[d.pos[r]];
      if (ex['t4'] case final v? when trumps[r] >= 4) s += v[0];
      if (ex['t5'] case final v? when trumps[r] >= 5) s += v[0];
      if (ex['pair'] case final v? when tops[r] >= 2) s += v[0];
      return s;
    }

    double train() {
      final t = _bestThresholds(d, score, 0, 400);
      return _value(d, (r) => score(r) >= t[d.pos[r]], false);
    }

    if (Platform.environment['OPT'] != null && ex.isNotEmpty) {
      var best = train();
      for (var round = 0; round < 6; round++) {
        var improved = false;
        for (final v in ex.values) {
          for (var i = 0; i < v.length; i++) {
            for (final step in [-10, 10, -5, 5]) {
              v[i] += step;
              final x = train();
              if (x > best + 1e-9) {
                best = x;
                improved = true;
              } else {
                v[i] -= step;
              }
            }
          }
        }
        if (!improved) break;
      }
    }
    final t = _bestThresholds(d, score, 0, 400);
    bool rule(int r) => score(r) >= t[d.pos[r]];
    stdout.writeln(
      '$path: value ${_value(d, rule, true).toStringAsFixed(3)}'
      ' (v9.1 ${_value(d, rules['v9.1 (shipped)']!, true).toStringAsFixed(3)})'
      '; thresholds ${t.map((x) => x / 10).join(' ')}; by seat '
      '${[for (var s = 0; s < 4; s++) _value(d, rule, true, seat: s).toStringAsFixed(3)].join(' ')}'
      '${ex.isEmpty ? '' : '; extras ${ex.map((k, v) => MapEntry(k, v.map((x) => x / 10).toList()))}'}',
    );
    _pairedError(d, rules['v9.1 (shipped)']!, rule);
  }
}

/// Mean gain over always passing, per decision, on test (or train) rows.
double _value(Data d, bool Function(int) picks, bool test, {int? seat}) {
  var sum = 0, m = 0;
  for (var r = 0; r < d.length; r++) {
    if (d.isTest[r] != test) continue;
    if (seat != null && d.pos[r] != seat) continue;
    m++;
    if (picks(r)) sum += d.gain[r];
  }
  return m == 0 ? 0 : sum / m;
}

/// For each seat, the threshold in [lo, hi] that wins most on training.
List<int> _bestThresholds(Data d, int Function(int) score, int lo, int hi) {
  final sums = List.generate(4, (_) => List<int>.filled(hi + 2, 0));
  for (var r = 0; r < d.length; r++) {
    if (d.isTest[r]) continue;
    final s = score(r).clamp(lo, hi + 1);
    sums[d.pos[r]][s] += d.gain[r];
  }
  return [
    for (var seat = 0; seat < 4; seat++)
      () {
        // Picking at threshold t takes every score >= t.
        var bestT = hi + 1, bestV = 0, acc = 0;
        for (var t = hi + 1; t >= lo; t--) {
          acc += sums[seat][t];
          if (acc > bestV) {
            bestV = acc;
            bestT = t;
          }
        }
        return bestT;
      }(),
  ];
}

void _pairedError(Data d, bool Function(int) a, bool Function(int) b) {
  final diffs = <int>[];
  for (var r = 0; r < d.length; r++) {
    if (!d.isTest[r]) continue;
    final x = (b(r) ? d.gain[r] : 0) - (a(r) ? d.gain[r] : 0);
    diffs.add(x);
  }
  final mean = diffs.fold(0, (s, x) => s + x) / diffs.length;
  var v = 0.0;
  for (final x in diffs) {
    v += (x - mean) * (x - mean);
  }
  final se = sqrt(v / (diffs.length - 1) / diffs.length);
  stdout.writeln(
    '  minus v9.1: '
    '${mean.toStringAsFixed(4)} ± ${se.toStringAsFixed(4)} points per '
    'decision (1 s.e.); they disagree on '
    '${diffs.where((x) => x != 0).length} of ${diffs.length} decisions',
  );
}

Float64List _solve(List<Float64List> a, Float64List b) {
  final n = b.length;
  final m = [for (final row in a) Float64List.fromList(row)];
  final x = Float64List.fromList(b);
  for (var i = 0; i < n; i++) {
    var p = i;
    for (var r = i + 1; r < n; r++) {
      if (m[r][i].abs() > m[p][i].abs()) p = r;
    }
    final row = m[i];
    m[i] = m[p];
    m[p] = row;
    final xi = x[i];
    x[i] = x[p];
    x[p] = xi;
    for (var r = i + 1; r < n; r++) {
      final f = m[r][i] / m[i][i];
      for (var c = i; c < n; c++) {
        m[r][c] -= f * m[i][c];
      }
      x[r] -= f * x[i];
    }
  }
  for (var i = n - 1; i >= 0; i--) {
    var s = x[i];
    for (var c = i + 1; c < n; c++) {
      s -= m[i][c] * x[c];
    }
    x[i] = s / m[i][i];
  }
  return x;
}
