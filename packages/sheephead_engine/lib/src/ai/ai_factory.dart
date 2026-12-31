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
import 'guide/bury_judge.dart';
import 'guide/guide_bury_advisor.dart';
import 'learned/learned_play_advisor.dart';
import 'learned/mlp.dart';
import 'learned/network.interface.dart';
import 'learned/play_encoder.dart';
import 'learned/strongest_network.g.dart';
import 'passive_ai.dart';
import 'phase_advisor.dart';
import 'principles/bank_sure_points.dart';
import 'principles/equal_cards.dart';
import 'principles/equal_cards.interface.dart';
import 'principles/name_equal_cards.dart';
import 'principles/no_ace_into_picker.dart';
import 'principles/picker_second_queen.dart';
import 'principles/points_to_strong_friend.dart';
import 'principles/second_hand_low.dart';
import 'principles/card_names.dart';
import 'principles/count_pick_advisor.dart';
import 'principles/pick_counter.dart';
import 'principles/pick_counter.interface.dart';
import 'principles/card_values.dart';
import 'principles/cover_friend.dart';
import 'principles/defender_leads_fail.dart';
import 'principles/defender_leads_trump.dart';
import 'principles/give_little_to_friend.dart';

import 'principles/defender_leads_late_trump.dart';
import 'principles/defender_trumps_high.dart';
import 'principles/lead_ace_into_bare_picker.dart';
import 'principles/lead_cheapest.dart';
import 'principles/lead_friends_throw.dart';
import 'principles/picker_leads_jack.dart';
import 'principles/shed_fewest_trump_points.dart';
import 'principles/trump_in_for_friend.dart';
import 'principles/lead_fail_ace.dart';
import 'principles/keep_partner_card_hidden.dart';
import 'principles/make_them_pay.dart';
import 'principles/only_card.dart';
import 'principles/partner_reader.dart';
import 'principles/keep_top_trump.dart';
import 'principles/trump_in_sure.dart';
import 'principles/leaster_play.dart';
import 'principles/partner_leads_trump.dart';
import 'principles/picker_cashes_aces_when_enemies_out.dart';
import 'principles/picker_cashes_boss.dart';
import 'principles/picker_leads_high_trump.dart';
import 'principles/picker_takes_a_trick.dart';
import 'principles/principled_play_advisor.dart';
import 'principles/safe_schmear.dart';
import 'principles/schmear_to_likely_partner.dart';
import 'principles/table_reader.dart';
import 'principles/table_reader.interface.dart';
import 'principles/timid_table_reader.dart';
import 'principles/throw_cheapest.dart';
import 'principles/win_cheaply.dart';
import 'blundering_ai.dart';
import 'per_decision_ai.dart';
import 'random_ai.dart';
import 'sheephead_ai.interface.dart';
import 'steal_advisor.dart';

/// Builds the AI object graph. The principled AI ("v11") and its thresholds
/// were chosen by seeded simulation; see `AI_PRINCIPLES.md` at the repo root.
class AiFactory implements IAiFactory {
  const AiFactory();

  /// The share of a novice's decisions that are random legal moves.
  static const _noviceBlunderRate = 0.25;

  /// Decoded once, on first use, and shared: it is read-only.
  static final INetwork _strongestNetwork = Mlp.fromBase64(
    strongestNetwork,
    strongestNetworkSizes,
  );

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
      AiKind.novice => _novice(config, seed),
      AiKind.strongest => AdvisedAi(
        pick: _pick(config),
        bury: _bury(config),
        steal: _steal(config),
        play: _learnedPlay(config),
      ),
    };
  }

  /// A beginner blunders on picks and cards, at random; burying, chopping
  /// and stealing stay the rules AI's, as a beginner rarely goes alone by
  /// accident.
  ISheepheadAi _novice(GameConfig config, int seed) {
    final rules = createAi(AiKind.rules, config, seed: seed);
    final random = RandomAi(Random(seed));
    return BlunderingAi(
      rules,
      PerDecisionAi(pick: random, bury: rules, steal: rules, play: random),
      Random(seed + 1),
      rate: _noviceBlunderRate,
    );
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

  IAdvisor _pick(GameConfig config) => CountPickAdvisor(
    _counter(config),
    config.partnerCard,
    TimidTableReader(_counter(config)),
  );

  IPickCounter _counter(GameConfig config) =>
      PickCounter(config, TrumpEvaluator(config.trumpOrder));

  IAdvisor _bury(GameConfig config) => GuideBuryAdvisor(
    TrumpEvaluator(config.trumpOrder),
    BuryJudge(config, TrumpEvaluator(config.trumpOrder), _counter(config)),
  );

  IAdvisor _steal(GameConfig config) => StealAdvisor(_counter(config));

  IAdvisor _learnedPlay(GameConfig config) {
    final trump = TrumpEvaluator(config.trumpOrder);
    final values = CardValues(trump, TrickResolver(trump));
    final partners = PartnerReader.forNetwork(config, values);
    return LearnedPlayAdvisor(
      TableReader(config, values, partners, partnerOddsToTrust: 90),
      PlayEncoder(config, partners),
      _strongestNetwork,
    );
  }

  @override
  IEqualCards createEqualCards(GameConfig config) {
    final trump = TrumpEvaluator(config.trumpOrder);
    return EqualCards(
      CardValues(trump, TrickResolver(trump)),
      config.partnerCard,
    );
  }

  IAdvisor _play(GameConfig config) {
    final trump = TrumpEvaluator(config.trumpOrder);
    final values = CardValues(trump, TrickResolver(trump));
    final names = CardNames(values);
    // "Make them pay" adjusts the card the principles chose to trump with;
    // a picker secretly holding the J♦ leads an equal card instead.
    // Playing last to a trick it wins, it banks the richest winning card.
    // Second to a trick: the picker takes 10+ points with a queen, not the
    // A♦ or 10♦; a defender plays second hand low on a cheap one.
    // Trumping in for a friend, it uses a trump nothing out can beat when it
    // holds one (v18).
    // A defender gives an ace or ten to a friend winning with a queen or
    // better, and doesn't lead a fail ace into a picker who plays last (v24).
    // A defender or partner keeps a queen or better off a trick its side
    // already has for sure (v17, v24).
    // Finally the hint names every card equal to the one chosen.
    final reader = _tableReader(config, values);
    return NameEqualCards(
      KeepTopTrump(
        NoAceIntoPicker(
          PointsToStrongFriend(
            TrumpInSure(
              SecondHandLow(
                PickerSecondQueen(
                  BankSurePoints(
                    KeepPartnerCardHidden(
                      MakeThemPay(_principled(config, values, names), trump),
                      values,
                      config.partnerCard,
                    ),
                    values,
                  ),
                  reader,
                  values,
                ),
                reader,
                values,
              ),
              reader,
              values,
            ),
            reader,
            values,
          ),
          reader,
          values,
        ),
        reader,
        values,
      ),
      EqualCards(values, config.partnerCard),
    );
  }

  /// Whom to schmear to is judged by the odds people are shown.
  ITableReader _tableReader(GameConfig config, CardValues values) =>
      TableReader(
        config,
        values,
        PartnerReader(config, values),
        suspects: PartnerReader.forNetwork(config, values),
      );

  /// Order matters: the first principle that applies decides the card.
  IAdvisor _principled(GameConfig config, CardValues values, CardNames names) {
    return PrincipledPlayAdvisor(_tableReader(config, values), [
      const OnlyCard(),
      LeasterPlay(values),
      // Leading.
      PickerCashesAcesWhenEnemiesOut(values),
      PickerCashesBoss(values),
      PickerLeadsJack(values),
      PickerLeadsHighTrump(values),
      PartnerLeadsTrump(values),
      LeadFriendsThrow(values),
      DefenderLeadsLateTrump(values),
      LeadAceIntoBarePicker(values),
      LeadFailAce(values),
      DefenderLeadsFail(values, names),
      DefenderLeadsTrump(values),
      LeadCheapest(values, names),
      // Following.
      // A picker with no trick yet takes a sure one, even from a friend.
      PickerTakesATrick(values),
      // A defender never schmears to the player likelier to be the hidden
      // partner, once the odds are 20 points apart, and trusts the other
      // behind them up to 70% (v22).
      SafeSchmear(
        values,
        names,
        isTrumpCounted: true,
        partnerDoubtLimit: 70,
        likelierPartnerGap: 20,
      ),
      SchmearToLikelyPartner(values, names),
      TrumpInForFriend(values),
      CoverFriend(values, isTrumpCounted: true),
      GiveLittleToFriend(values, names),
      DefenderTrumpsHigh(values),
      WinCheaply(values),
      ShedFewestTrumpPoints(values),
      ThrowCheapest(values, names, isStopperKept: true),
    ]);
  }
}
