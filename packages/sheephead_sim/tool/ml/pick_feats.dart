// Scratch: tests extra terms for the weight-based pick rule on
// pick_label.dart's CSV. Each model is the base (card weights + seat) plus
// some extra terms, fitted by least squares on training deals; the rule
// picks when the predicted gain is above 0. Scored on held-out deals
// (seeds ending 0 or 5) against the base model and v9.1.
//
//   dart run tool/ml/pick_feats.dart labels.csv [more.csv ...]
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

int _index(String card) {
  final [suit, rank] = card.split(':');
  return _suits.indexOf(suit) * 8 + _ranks.indexOf(rank);
}

final _qc = _index('clubs:queen');
final _7d = _index('diamonds:seven');
final _qs = _index('spades:queen');
final _jd = _index('diamonds:jack');

bool _isTrump(int c) => c ~/ 8 == 3 || c % 8 == 4 || c % 8 == 5;
bool _isFailAceTen(int c) => !_isTrump(c) && (c % 8 == 7 || c % 8 == 3);

class Row {
  Row(this.pos, this.cards, this.gain, this.ai, this.isTest);
  final int pos;
  final List<int> cards;
  final int gain;
  final bool ai;
  final bool isTest;

  late final trump = cards.where(_isTrump).length;
  late final top3 = [_qc, _7d, _qs].where(cards.contains).length;
  late final hasJd = cards.contains(_jd);
  late final aceTen = cards.where(_isFailAceTen).length;
  late final voids = [
    for (var s = 0; s < 3; s++)
      if (!cards.any((c) => c ~/ 8 == s && !_isTrump(c))) s,
  ].length;
}

/// Extra terms beyond the base model, by name.
final _extras = <String, List<double Function(Row)>>{
  'base (cards + seat)': [],
  '+ 4th trump bonus': [(r) => r.trump >= 4 ? 1 : 0],
  '+ 4th and 5th trump bonus': [
    (r) => r.trump >= 4 ? 1 : 0,
    (r) => r.trump >= 5 ? 1 : 0,
  ],
  '+ top-trump pairs': [
    (r) => r.cards.contains(_qc) && r.cards.contains(_7d) ? 1 : 0,
    (r) => r.cards.contains(_qc) && r.cards.contains(_qs) ? 1 : 0,
    (r) => r.cards.contains(_7d) && r.cards.contains(_qs) ? 1 : 0,
  ],
  '+ voids': [(r) => r.voids.toDouble()],
  '+ J♦ by seat': [
    for (var s = 0; s < 3; s++) (r) => r.hasJd && r.pos == s ? 1 : 0,
  ],
  '+ fail ace/ten by seat': [
    for (var s = 0; s < 3; s++) (r) => r.pos == s ? r.aceTen.toDouble() : 0,
  ],
  '+ trump count by seat': [
    for (var s = 0; s < 3; s++) (r) => r.pos == s ? r.trump.toDouble() : 0,
  ],
  '+ all of the above': [
    (r) => r.trump >= 4 ? 1 : 0,
    (r) => r.trump >= 5 ? 1 : 0,
    (r) => r.cards.contains(_qc) && r.cards.contains(_7d) ? 1 : 0,
    (r) => r.cards.contains(_qc) && r.cards.contains(_qs) ? 1 : 0,
    (r) => r.cards.contains(_7d) && r.cards.contains(_qs) ? 1 : 0,
    (r) => r.voids.toDouble(),
    for (var s = 0; s < 3; s++) (r) => r.hasJd && r.pos == s ? 1 : 0,
    for (var s = 0; s < 3; s++) (r) => r.pos == s ? r.aceTen.toDouble() : 0,
    for (var s = 0; s < 3; s++) (r) => r.pos == s ? r.trump.toDouble() : 0,
  ],
};

void main(List<String> files) {
  final rows = <Row>[];
  for (final f in files) {
    for (final line in File(f).readAsLinesSync()) {
      final p = line.split(',');
      if (p.length != 7) continue;
      final cards = p[3].split(' ');
      if (cards.length != 6) continue;
      rows.add(
        Row(
          int.parse(p[2]),
          cards.map(_index).toList(),
          int.parse(p[5]) - int.parse(p[6]),
          p[4] == '1',
          int.parse(p[0]) % 5 == 0,
        ),
      );
    }
  }
  final test = rows.where((r) => r.isTest).toList();
  stdout.writeln('decisions: ${rows.length} (held out ${test.length})');

  double value(bool Function(Row) picks) =>
      test.fold(0, (s, r) => s + (picks(r) ? r.gain : 0)) / test.length;
  final v9 = value((r) => r.ai);
  stdout.writeln('v9.1 held-out value: ${v9.toStringAsFixed(4)}\n');

  bool Function(Row)? baseRule;
  for (final MapEntry(key: name, value: extra) in _extras.entries) {
    final model = _fit(rows, extra);
    bool rule(Row r) => model(r) > 0;
    baseRule ??= rule;
    final v = value(rule);
    final (d, se) = _paired(test, baseRule, rule);
    stdout.writeln(
      '${name.padRight(28)} ${v.toStringAsFixed(4)}  vs base '
      '${d >= 0 ? '+' : ''}${d.toStringAsFixed(4)} ± ${se.toStringAsFixed(4)}',
    );
  }

  // A flexible hand-only model: the mean gain in each cell of seat × trump
  // count × top-three count × J♦ × fail aces/tens, from training deals.
  // Pick when the cell's mean is above 0 (cells with few deals fall back
  // to the base model).
  final cells = <String, (int, int)>{};
  String key(Row r) =>
      '${r.pos} ${r.trump} ${r.top3} ${r.hasJd} ${min(r.aceTen, 3)} '
      '${r.cards.contains(_qc)}';
  for (final r in rows.where((r) => !r.isTest)) {
    final (s, n) = cells[key(r)] ?? (0, 0);
    cells[key(r)] = (s + r.gain, n + 1);
  }
  final base = baseRule!;
  bool cellRule(Row r) {
    final (s, n) = cells[key(r)] ?? (0, 0);
    return n >= 200 ? s > 0 : base(r);
  }

  final (d, se) = _paired(test, base, cellRule);
  stdout.writeln(
    '\nflexible cell model         ${value(cellRule).toStringAsFixed(4)}  vs base '
    '${d >= 0 ? '+' : ''}${d.toStringAsFixed(4)} ± ${se.toStringAsFixed(4)} '
    '(${cells.length} cells)',
  );
}

/// Least squares: gain ~ seat + card weights (fail 9s = 0) + extras.
double Function(Row) _fit(List<Row> rows, List<double Function(Row)> extra) {
  final cardCol = <int, int>{};
  for (var c = 0; c < 32; c++) {
    if (c ~/ 8 < 3 && c % 8 == 2) continue; // fail 9s: baseline
    if (c ~/ 8 < 3 && c % 8 < 2) continue; // fail 7s and 8s: not dealt
    cardCol[c] = 4 + cardCol.length;
  }
  final k = 4 + cardCol.length + extra.length;
  final ata = List.generate(k, (_) => Float64List(k));
  final aty = Float64List(k);
  final x = Float64List(k);
  final idx = <int>[];
  void features(Row r) {
    x.fillRange(0, k, 0);
    idx.clear();
    x[r.pos] = 1;
    idx.add(r.pos);
    for (final c in r.cards) {
      final col = cardCol[c];
      if (col == null) continue;
      x[col] = 1;
      idx.add(col);
    }
    for (final (i, f) in extra.indexed) {
      final col = 4 + cardCol.length + i;
      x[col] = f(r);
      if (x[col] != 0) idx.add(col);
    }
  }

  for (final r in rows) {
    if (r.isTest) continue;
    features(r);
    for (final a in idx) {
      aty[a] += x[a] * r.gain;
      for (final b in idx) {
        ata[a][b] += x[a] * x[b];
      }
    }
  }
  for (var i = 0; i < k; i++) {
    ata[i][i] += 1e-3;
  }
  final w = _solve(ata, aty);
  return (r) {
    features(r);
    var s = 0.0;
    for (final a in idx) {
      s += w[a] * x[a];
    }
    return s;
  };
}

(double, double) _paired(
  List<Row> test,
  bool Function(Row) a,
  bool Function(Row) b,
) {
  final diffs = [
    for (final r in test) (b(r) ? r.gain : 0) - (a(r) ? r.gain : 0),
  ];
  final mean = diffs.fold(0, (s, x) => s + x) / diffs.length;
  var v = 0.0;
  for (final x in diffs) {
    v += (x - mean) * (x - mean);
  }
  return (mean, sqrt(v / (diffs.length - 1) / diffs.length));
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
