// Every research tool must still compile: they are excluded from
// analysis, so this test is what catches an engine change breaking one.
// (ml_common, players and v11_rules have no main; the tools import them.)
@TestOn('vm')
library;

import '../tool/daily_oracle.dart' as daily_oracle;
import '../tool/eager_pick.dart' as eager_pick;
import '../tool/ml/bench.dart' as bench;
import '../tool/ml/choice_duel.dart' as choice_duel;
import '../tool/ml/choice_fit.dart' as choice_fit;
import '../tool/ml/choice_label.dart' as choice_label;
import '../tool/ml/disagree.dart' as disagree;
import '../tool/ml/duel.dart' as duel;
import '../tool/ml/judge.dart' as judge;
import '../tool/ml/label.dart' as label;
import '../tool/ml/log.dart' as log;
import '../tool/ml/match.dart' as match;
import '../tool/ml/pick_duel.dart' as pick_duel;
import '../tool/ml/pick_feats.dart' as pick_feats;
import '../tool/ml/pick_fit.dart' as pick_fit;
import '../tool/ml/pick_label.dart' as pick_label;
import '../tool/ml/replay.dart' as replay;
import 'package:test/test.dart';

void main() {
  test('every research tool compiles', () {
    // Then
    expect([
      daily_oracle.main,
      eager_pick.main,
      bench.main,
      choice_duel.main,
      choice_fit.main,
      choice_label.main,
      disagree.main,
      duel.main,
      judge.main,
      label.main,
      log.main,
      match.main,
      pick_duel.main,
      pick_feats.main,
      pick_fit.main,
      pick_label.main,
      replay.main,
    ], everyElement(isNotNull));
  });
}
