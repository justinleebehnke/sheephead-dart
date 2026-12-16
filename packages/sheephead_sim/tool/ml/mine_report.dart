// Scratch: merges mine.dart's files and ranks the situations where doing
// something else than the AI gains on average. Prints, per level of detail,
// the situations whose gain interval lies wholly above zero, ranked by
// what changing every such decision would gain a deal (mean x frequency).
//
// The intervals are optimistic: alternatives from the same deal are not
// independent, and thousands of situations are tested at once, so some
// will clear zero by luck. Use a strict z (default 3.5) and treat every
// line as a lead for a duplicate-deal duel (duel.sh), never as a result.
//
//   mine_report FILE... [--z 3.5] [--min 300] [--top 40] [--grep TEXT]
import 'dart:io';
import 'dart:math';

void main(List<String> args) {
  var z = 3.5, minN = 300, top = 40;
  String? filter;
  final files = <String>[];
  for (var i = 0; i < args.length; i++) {
    switch (args[i]) {
      case '--z':
        z = double.parse(args[++i]);
      case '--min':
        minN = int.parse(args[++i]);
      case '--top':
        top = int.parse(args[++i]);
      case '--grep':
        filter = args[++i];
      default:
        files.add(args[i]);
    }
  }
  var deals = 0;
  final totals = <String, List<double>>{};
  for (final f in files) {
    for (final line in File(f).readAsLinesSync()) {
      if (line.startsWith('# deals ')) {
        deals += int.parse(line.substring(8));
        continue;
      }
      final p = line.split('\t');
      final t = totals.putIfAbsent(p[0], () => [0, 0, 0]);
      for (var k = 0; k < 3; k++) {
        t[k] += double.parse(p[k + 1]);
      }
    }
  }
  print('$deals deals (x4 seats), ${totals.length} keys; z = $z\n');
  for (final level in ['1', '2', '3']) {
    final rows = <(String, int, double, double, double)>[];
    totals.forEach((key, t) {
      if (!key.startsWith('$level|')) return;
      if (filter != null && !key.contains(filter)) return;
      final n = t[0];
      if (n < minN) return;
      final mean = t[1] / n;
      final sd = sqrt(max(0, (t[2] - n * mean * mean) / (n - 1)));
      final half = z * sd / sqrt(n);
      if (mean - half <= 0) return;
      rows.add((key.substring(2), n.toInt(), mean, half, t[1] / deals));
    });
    rows.sort((a, b) => b.$5.compareTo(a.$5));
    print('== level $level: ${rows.length} situations clear zero ==');
    print(
      '${'per deal'.padLeft(9)} ${'mean'.padLeft(7)} '
      '${'±'.padLeft(6)} ${'n'.padLeft(8)}  situation (AI>instead)',
    );
    for (final r in rows.take(top)) {
      print(
        '${r.$5.toStringAsFixed(4).padLeft(9)} '
        '${r.$3.toStringAsFixed(2).padLeft(7)} '
        '${r.$4.toStringAsFixed(2).padLeft(6)} ${'${r.$2}'.padLeft(8)}  '
        '${r.$1}',
      );
    }
    print('');
  }
}
