import 'dart:math';

import '../game_config.dart';
import '../game_observer.interface.dart';
import '../game_session.interface.dart';
import '../player_id.dart';
import '../trick_resolver.dart';
import '../trump_evaluator.dart';
import 'advised_ai.dart';
import 'advisor.interface.dart';
import 'ai_factory.interface.dart';
import 'ai_kind.dart';
import 'ai_player.dart';
import 'bury_advisor.dart';
import 'duck_rule.dart';
import 'hand_evaluator.dart';
import 'keep_stopper_rule.dart';
import 'lead_fail_rule.dart';
import 'lead_trump_rule.dart';
import 'passive_ai.dart';
import 'phase_advisor.dart';
import 'pick_advisor.dart';
import 'play_advisor.dart';
import 'play_analyst.dart';
import 'random_ai.dart';
import 'schmear_rule.dart';
import 'sheephead_ai.interface.dart';
import 'steal_advisor.dart';
import 'take_trick_rule.dart';

/// Builds the AI object graph. Thresholds here were chosen by simulation
/// (see `bin/simulate.dart` in the CLI package), not by feel.
class AiFactory implements IAiFactory {
  const AiFactory();

  static const _pickThreshold = 8;
  static const _stealThreshold = 13;
  static const _chopThreshold = 12;
  static const _stopperWorthTaking = 10;

  @override
  ISheepheadAi createAi(AiKind kind, GameConfig config, {required int seed}) {
    return switch (kind) {
      AiKind.random => RandomAi(Random(seed)),
      AiKind.passive => const PassiveAi(),
      AiKind.rules => AdvisedAi(
        pick: _pick(config),
        bury: _bury(config),
        steal: _steal(config),
        play: _play(config),
      ),
    };
  }

  @override
  IGameObserver createPlayer(
    IGameSession session,
    PlayerId id,
    ISheepheadAi ai,
  ) => AiPlayer(session, id, ai);

  @override
  IAdvisor createAdvisor(GameConfig config) => PhaseAdvisor(
    pick: _pick(config),
    bury: _bury(config),
    steal: _steal(config),
    play: _play(config),
  );

  IAdvisor _pick(GameConfig config) =>
      PickAdvisor(HandEvaluator(config), threshold: _pickThreshold);

  IAdvisor _steal(GameConfig config) =>
      StealAdvisor(HandEvaluator(config), threshold: _stealThreshold);

  IAdvisor _bury(GameConfig config) => BuryAdvisor(
    config,
    TrumpEvaluator(config.trumpOrder),
    HandEvaluator(config),
    chopThreshold: _chopThreshold,
  );

  IAdvisor _play(GameConfig config) {
    final trump = TrumpEvaluator(config.trumpOrder);
    final hands = HandEvaluator(config);
    final shared = [
      SchmearRule(trump, hands),
      TakeTrickRule(trump, hands),
      DuckRule(trump, hands),
    ];
    return PlayAdvisor(
      PlayAnalyst(TrickResolver(trump), trump),
      [LeadTrumpRule(trump, hands), ...shared],
      [
        LeadFailRule(trump),
        KeepStopperRule(trump, worthTaking: _stopperWorthTaking),
        ...shared,
      ],
    );
  }
}
