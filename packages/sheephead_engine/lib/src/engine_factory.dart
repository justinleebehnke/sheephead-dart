import 'dart:math';

import 'command_interpreter.dart';
import 'ai/principles/card_values.dart';
import 'ai/principles/partner_reader.dart';
import 'dealer.dart';
import 'engine_factory.interface.dart';
import 'event_reducer.dart';
import 'follow_suit_rules.dart';
import 'game_config.dart';
import 'game_flow.dart';
import 'game_session.interface.dart';
import 'hand_scorer.dart';
import 'hand_settlement.dart';
import 'leaster_scorer.dart';
import 'hand_sorter.dart';
import 'lay_down_judge.dart';
import 'random_shuffler.dart';
import 'seat_order.dart';
import 'sheephead_game_session.dart';
import 'shuffler.interface.dart';
import 'trick_auto_player.dart';
import 'trick_resolver.dart';
import 'trump_evaluator.dart';
import 'view_projector.dart';

/// Builds the engine's object graph. The only place engine classes are
/// constructed.
class EngineFactory implements IEngineFactory {
  const EngineFactory();

  @override
  IGameSession createSession(GameConfig config, IShuffler shuffler) {
    final required = config.playerCount * config.handSize + config.blindSize;
    final actual = config.deckComposition.cards.length;
    if (required != actual) {
      throw ArgumentError(
        'Deck has $actual cards but config requires $required '
        '(${config.playerCount} × ${config.handSize} + '
        '${config.blindSize} blind).',
      );
    }
    final trump = TrumpEvaluator(config.trumpOrder);
    final order = SeatOrder(config);
    final playRules = FollowSuitRules(trump);
    return SheepheadGameSession(
      CommandInterpreter(config, playRules),
      EventReducer(
        config,
        TrickResolver(trump),
        trump,
        HandScorer(config, trump, order, HandSettlement(config, trump)),
        LeasterScorer(config, order),
        order,
      ),
      GameFlow(
        config,
        Dealer(config, shuffler, order),
        TrickAutoPlayer(
          config,
          playRules,
          LayDownJudge(config, TrickResolver(trump), trump),
          order,
        ),
      ),
      ViewProjector(
        config,
        playRules,
        trump,
        PartnerReader(config, CardValues(trump, TrickResolver(trump))),
        HandSorter(trump),
        order,
      ),
    );
  }

  @override
  IShuffler createShuffler(int seed) => RandomShuffler(Random(seed));
}
