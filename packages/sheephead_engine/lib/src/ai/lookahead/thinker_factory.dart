import 'dart:math';

import '../../follow_suit_rules.dart';
import '../../game_config.dart';
import '../../hand_settlement.dart';
import '../../random_shuffler.dart';
import '../../trick_resolver.dart';
import '../../trump_evaluator.dart';
import '../ai_factory.interface.dart';
import '../principles/card_values.dart';
import 'deal_imaginer.dart';
import 'hand_playout.dart';
import 'hand_so_far_reader.dart';
import 'imagined_view.dart';
import 'playout_scorer.dart';
import 'thinker.dart';
import 'thinker.interface.dart';
import 'thinker_factory.interface.dart';
import 'thought_writer.dart';

/// Everyone in an imagined hand plays as the hint would have them.
class ThinkerFactory implements IThinkerFactory {
  const ThinkerFactory(this._ais);

  final IAiFactory _ais;

  @override
  IThinker create(GameConfig config, {required int seed}) {
    final trump = TrumpEvaluator(config.trumpOrder);
    final resolver = TrickResolver(trump);
    final values = CardValues(trump, resolver);
    final hint = _ais.createAdvisor(config);
    return Thinker(
      hint,
      _ais.createEqualCards(config),
      HandSoFarReader(config, values),
      DealImaginer(config, values, RandomShuffler(Random(seed))),
      HandPlayout(
        hint,
        ImaginedView(config),
        FollowSuitRules(trump),
        resolver,
        trump,
      ),
      PlayoutScorer(config, trump, HandSettlement(config, trump)),
      const ThoughtWriter(),
    );
  }
}
