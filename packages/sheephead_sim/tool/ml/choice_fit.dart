// Scratch: fits steal and chop rules to choice_label.dart's CSV and scores
// them against v10's own choices on held-out deals (seeds ending 0 or 5).
//
//   dart run tool/ml/choice_fit.dart steal|chop choices.csv [more.csv ...]
//
// For steal the cards are the offered seat's hand and the group is how
// many seats were offered before it (0 = first after the picker). For
// chop the cards are the six the picker keeps and the group is the
// picker's seat (0 = dealer's left ... 3 = dealer). Each deal was played
// both ways, so a rule's value is exact: "yes" points if it says yes, "no"
// points if not; reported as the gain over always saying no.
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
bool _isTrump(int c) => c ~/ 8 == 3 || c % 8 == 4 || c % 8 == 5;
int _points(int c) => const [0, 0, 0, 10, 2, 3, 4, 11][c % 8];

final _qc = _index('clubs:queen');
final _7d = _index('diamonds:seven');
final _qs = _index('spades:queen');
final _jd = _index('diamonds:jack');

/// The v10 pick count (J♦ at its first-seat −1).
int _count(int c) {
  if (c == _jd) return -1;
  if (_isTrump(c)) return 5 + (c == _qc ? 4 : (c == _7d || c == _qs ? 2 : 0));
  return c % 8 == 7 || c % 8 == 3 ? 1 : 0;
}

class Row {
  Row(this.group, this.cards, this.extra, this.gain, this.ai, this.isTest);
  final int group;
  final List<int> cards;
  final int extra; // chop: card points buried; steal: picker's seat
  final int gain; // yes points - no points
  final bool ai;
  final bool isTest;
  late final count = cards.fold(0, (s, c) => s + _count(c));
}

void main(List<String> args) {
  final kind = args[0];
  final rows = <Row>[];
  for (final f in args.skip(1)) {
    for (final line in File(f).readAsLinesSync()) {
      final p = line.split(',');
      if (p[0] != kind) continue;
      final seed = int.parse(p[1]);
      if (kind == 'steal' && p.length == 9) {
        final me = int.parse(p[3]), picker = int.parse(p[4]);
        rows.add(
          Row(
            (me - picker - 1) % 4,
            p[5].split(' ').map(_index).toList(),
            picker,
            int.parse(p[7]) - int.parse(p[8]),
            p[6] == '1',
            seed % 5 == 0,
          ),
        );
      } else if (kind == 'chop' && p.length == 9) {
        final buried = p[5].split(' ').map(_index);
        rows.add(
          Row(
            int.parse(p[3]),
            p[4].split(' ').map(_index).toList(),
            buried.fold(0, (s, c) => s + _points(c)),
            int.parse(p[7]) - int.parse(p[8]),
            p[6] == '1',
            seed % 5 == 0,
          ),
        );
      }
    }
  }
  final train = rows.where((r) => !r.isTest).toList();
  final test = rows.where((r) => r.isTest).toList();
  final groups = rows.map((r) => r.group).toSet().toList()..sort();
  stdout.writeln(
    '$kind decisions: ${rows.length} (held out ${test.length}); '
    'groups ${groups.join(' ')}',
  );
  for (final g in groups) {
    final n = rows.where((r) => r.group == g).length;
    final yes = rows.where((r) => r.group == g && r.gain > 0).length;
    stdout.writeln(
      '  group $g: $n decisions, saying yes wins on '
      '${(100 * yes / n).toStringAsFixed(1)}%',
    );
  }

  // Least squares: gain ~ group + card weights (+ extra), fail 9s = 0.
  final cols = <int, int>{};
  for (var c = 0; c < 32; c++) {
    if (c ~/ 8 < 3 && c % 8 <= 2) continue; // fail 7, 8 (not dealt), 9 (base)
    cols[c] = 4 + cols.length;
  }
  final k = 4 + cols.length + 1;
  final ata = List.generate(k, (_) => Float64List(k));
  final aty = Float64List(k);
  List<(int, double)> feats(Row r) => [
    (r.group, 1),
    for (final c in r.cards) ?(cols[c] == null ? null : (cols[c]!, 1.0)),
    if (kind == 'chop') (k - 1, r.extra.toDouble()),
  ];
  for (final r in train) {
    final f = feats(r);
    for (final (a, x) in f) {
      aty[a] += x * r.gain;
      for (final (b, y) in f) {
        ata[a][b] += x * y;
      }
    }
  }
  for (var i = 0; i < k; i++) {
    ata[i][i] += 1e-3;
  }
  final w = _solve(ata, aty);
  double ls(Row r) => feats(r).fold(0.0, (s, f) => s + w[f.$1] * f.$2);

  stdout.writeln('\nLeast-squares card values (fail 9 = 0):');
  final order = [
    'clubs:queen', 'diamonds:seven', 'spades:queen', 'hearts:queen', //
    'diamonds:queen', 'clubs:jack', 'spades:jack', 'hearts:jack',
    'diamonds:jack', 'diamonds:ace', 'diamonds:ten', 'diamonds:king',
    'diamonds:nine', 'diamonds:eight', 'clubs:ace', 'clubs:ten',
    'clubs:king', 'spades:ace', 'spades:ten', 'spades:king', 'hearts:ace',
    'hearts:ten', 'hearts:king',
  ].map(_index);
  stdout.writeln(
    order
        .map(
          (c) =>
              '${_name(c)} ${(cols[c] == null ? 0 : w[cols[c]!]).toStringAsFixed(1)}',
        )
        .join(', '),
  );
  stdout.writeln(
    'group terms: ${[for (final g in groups) w[g].toStringAsFixed(1)].join(' ')}'
    '${kind == 'chop' ? '; per buried card point ${w[k - 1].toStringAsFixed(2)}' : ''}',
  );

  // The pick count with the best threshold per group, tuned on training.
  final best = <int, int>{};
  for (final g in groups) {
    var bestT = 999, bestV = 0;
    for (var t = -10; t <= 60; t++) {
      final v = train
          .where((r) => r.group == g && r.count >= t)
          .fold(0, (s, r) => s + r.gain);
      if (v > bestV) {
        bestV = v;
        bestT = t;
      }
    }
    best[g] = bestT;
  }
  // One threshold for every group: simplest to teach.
  var oneT = 999, oneV = 0;
  for (var t = -10; t <= 60; t++) {
    final v = train.where((r) => r.count >= t).fold(0, (s, r) => s + r.gain);
    if (v > oneV) {
      oneV = v;
      oneT = t;
    }
  }

  double valueOf(bool Function(Row) yes, [int? g]) {
    final rs = g == null ? test : test.where((r) => r.group == g).toList();
    return rs.fold(0, (s, r) => s + (yes(r) ? r.gain : 0)) / rs.length;
  }

  Map<int, int> tune(int Function(Row) score) => {
    for (final g in groups)
      g: () {
        var bestT = 999, bestV = 0;
        for (var t = -10; t <= 80; t++) {
          final v = train
              .where((r) => r.group == g && score(r) >= t)
              .fold(0, (s, r) => s + r.gain);
          if (v > bestV) {
            bestV = v;
            bestT = t;
          }
        }
        return bestT;
      }(),
  };
  int withBury(Row r) => r.count + r.extra ~/ 10;
  final buryT = tune(withBury);
  stdout.writeln(
    'count + buried points / 10, thresholds: '
    '${[for (final g in groups) '$g:${buryT[g]}'].join(' ')}',
  );
  final rules = <String, bool Function(Row)>{
    'v10 (shipped)': (r) => r.ai,
    'never': (r) => false,
    'least squares > 0': (r) => ls(r) > 0,
    'pick count >= best per group': (r) => r.count >= best[r.group]!,
    'pick count >= one threshold ($oneT)': (r) => r.count >= oneT,
    if (kind == 'chop')
      'count + buried/10 >= best per group': (r) =>
          withBury(r) >= buryT[r.group]!,
    'hindsight ceiling': (r) => r.gain > 0,
  };
  stdout.writeln(
    '\nthresholds per group: '
    '${[for (final g in groups) '$g:${best[g]}'].join(' ')}',
  );
  stdout.writeln('\nHeld out: average points per decision over always "no"');
  stdout.writeln(
    '${'rule'.padRight(36)} all     ${groups.map((g) => 'g$g'.padLeft(7)).join()}   yes%',
  );
  for (final MapEntry(:key, :value) in rules.entries) {
    final yes = test.where(value).length;
    stdout.writeln(
      '${key.padRight(36)} ${_fmt(valueOf(value))}'
      '${groups.map((g) => _fmt(valueOf(value, g))).join()}'
      '  ${(100 * yes / test.length).toStringAsFixed(1).padLeft(5)}',
    );
  }
  final diffs = [
    for (final r in test)
      (rules['pick count >= best per group']!(r) ? r.gain : 0) -
          (r.ai ? r.gain : 0),
  ];
  final mean = diffs.fold(0, (s, x) => s + x) / diffs.length;
  var v = 0.0;
  for (final x in diffs) {
    v += (x - mean) * (x - mean);
  }
  stdout.writeln(
    '\npick count (per group) minus v10: '
    '${mean.toStringAsFixed(4)} ± '
    '${sqrt(v / (diffs.length - 1) / diffs.length).toStringAsFixed(4)}',
  );
}

String _fmt(double v) => v.toStringAsFixed(3).padLeft(7);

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
    if (m[i][i].abs() < 1e-12) continue;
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
    x[i] = m[i][i].abs() < 1e-12 ? 0 : s / m[i][i];
  }
  return x;
}
