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
import 'guide/guide_bury_advisor.dart';
import 'guide/guide_pick_advisor.dart';
import 'guide/guide_pick_patterns.dart';
import 'guide/guide_seat_rule.dart';
import 'guide/sampling_blind_estimator.dart';
import 'hand_evaluator.dart';
import 'passive_ai.dart';
import 'phase_advisor.dart';
import 'principles/card_values.dart';
import 'principles/cover_friend.dart';
import 'principles/defender_leads_fail.dart';
import 'principles/defender_leads_trump.dart';
import 'principles/give_little_to_friend.dart';
import 'principles/keep_high_trump.dart';
import 'principles/lead_cheapest.dart';
import 'principles/lead_fail_ace.dart';
import 'principles/only_card.dart';
import 'principles/leaster_play.dart';
import 'principles/partner_leads_trump.dart';
import 'principles/picker_cashes_boss.dart';
import 'principles/picker_leads_high_trump.dart';
import 'principles/principled_play_advisor.dart';
import 'principles/safe_schmear.dart';
import 'principles/seat_pick_adjuster.dart';
import 'principles/table_reader.dart';
import 'principles/throw_cheapest.dart';
import 'principles/win_cheaply.dart';
import 'random_ai.dart';
import 'sheephead_ai.interface.dart';
import 'steal_advisor.dart';

/// Builds the AI object graph. The principled AI ("v6") and its thresholds
/// were chosen by seeded simulation; see `AI_PRINCIPLES.md` at the repo root.
class AiFactory implements IAiFactory {
  const AiFactory();

  static const _stealThreshold = 13;

  /// The hint advisor's blind estimates are seeded so a hint is repeatable.
  static const _advisorSeed = 0;

  @override
  ISheepheadAi createAi(AiKind kind, GameConfig config, {required int seed}) {
    return switch (kind) {
      AiKind.random => RandomAi(Random(seed)),
      AiKind.passive => const PassiveAi(),
      AiKind.rules => AdvisedAi(
        pick: _pick(config, Random(seed)),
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
    pick: _pick(config, Random(_advisorSeed)),
    bury: _bury(config),
    steal: _steal(config),
    play: _play(config),
  );

  IAdvisor _pick(GameConfig config, Random random) {
    final trump = TrumpEvaluator(config.trumpOrder);
    final patterns = GuidePickPatterns(config, trump);
    return SeatPickAdjuster(
      GuidePickAdvisor(
        patterns,
        SamplingBlindEstimator(config, trump, GuideSeatRule(patterns), random),
        config,
      ),
      HandEvaluator(config),
      config,
    );
  }

  IAdvisor _bury(GameConfig config) => GuideBuryAdvisor(
    config,
    TrumpEvaluator(config.trumpOrder),
    HandEvaluator(config),
  );

  IAdvisor _steal(GameConfig config) =>
      StealAdvisor(HandEvaluator(config), threshold: _stealThreshold);

  /// Order matters: the first principle that applies decides the card.
  IAdvisor _play(GameConfig config) {
    final trump = TrumpEvaluator(config.trumpOrder);
    final values = CardValues(trump, TrickResolver(trump));
    return PrincipledPlayAdvisor(TableReader(config, values), [
      const OnlyCard(),
      LeasterPlay(values),
      // Leading.
      PickerCashesBoss(values),
      PickerLeadsHighTrump(values),
      PartnerLeadsTrump(values),
      LeadFailAce(values),
      DefenderLeadsFail(values),
      DefenderLeadsTrump(values),
      LeadCheapest(values),
      // Following.
      SafeSchmear(values),
      CoverFriend(values),
      GiveLittleToFriend(values),
      WinCheaply(values),
      KeepHighTrump(values),
      ThrowCheapest(values),
    ]);
  }
}
