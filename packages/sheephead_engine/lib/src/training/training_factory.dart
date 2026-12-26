import '../card.dart';
import '../game_config.dart';
import '../hand_sorter.dart';
import '../shuffler.interface.dart';
import '../trump_evaluator.dart';
import '../follow_suit_rules.dart';
import 'fast_rules.dart';
import 'follow_drill.dart';
import 'follow_drill.interface.dart';
import 'follow_question_maker.dart';
import '../trick_resolver.dart';
import '../ai/principles/pick_counter.dart';
import '../ai/guide/bury_judge.dart';
import '../hand_settlement.dart';
import 'agreement_rater.dart';
import 'bury_question_maker.dart';
import 'choice_drill.dart';
import 'choice_drill.interface.dart';
import 'choice_lesson.dart';
import 'choice_question_maker.interface.dart';
import 'chop_question_maker.dart';
import 'count_question_maker.dart';
import 'card_value_question_maker.dart';
import 'pick_count_question_maker.dart';
import 'pick_fast_question_maker.dart';
import 'doubles_question_maker.dart';
import 'hand_simulator.dart';
import 'lead_question_maker.dart';
import 'leaster_question_maker.dart';
import 'partner_find_question_maker.dart';
import 'partner_rules_question_maker.dart';
import 'schmear_question_maker.dart';
import 'scoring_question_maker.dart';
import 'steal_question_maker.dart';
import 'timid_table_question_maker.dart';
import 'trick_points_question_maker.dart';
import 'trump_count_question_maker.dart';
import 'pair_drill.dart';
import 'points_drill.dart';
import 'points_drill.interface.dart';
import 'trick_drill.dart';
import 'trick_drill.interface.dart';
import 'trick_question_maker.dart';
import 'pair_drill.interface.dart';
import 'star_rater.dart';
import 'strength_judge.dart';
import 'strength_stage.dart';
import 'star_rater.interface.dart';
import 'training_factory.interface.dart';
import 'trump_fail_drill.dart';
import 'trump_fail_drill.interface.dart';

class TrainingFactory implements ITrainingFactory {
  const TrainingFactory();

  @override
  ITrumpFailDrill trumpFail(GameConfig config, IShuffler shuffler) =>
      TrumpFailDrill(
        shuffler.shuffle(config.deckComposition.cards),
        TrumpEvaluator(config.trumpOrder),
      );

  @override
  IPairDrill strength(
    GameConfig config,
    IShuffler shuffler,
    StrengthStage stage,
  ) {
    final trump = TrumpEvaluator(config.trumpOrder);
    final judge = StrengthJudge(trump);
    const seven = Card(Suit.diamonds, Rank.seven);
    bool isHigh(Card c) => c.rank == Rank.queen || c.rank == Rank.jack;
    bool isLowDiamond(Card c) =>
        c.suit == Suit.diamonds && !isHigh(c) && c != seven;
    bool inPool(Card c) => switch (stage) {
      StrengthStage.failSuit => !trump.isTrump(c),
      StrengthStage.lowDiamonds => isLowDiamond(c),
      StrengthStage.jacks => c.rank == Rank.jack || isLowDiamond(c),
      StrengthStage.queens => isHigh(c),
      StrengthStage.sevenOfDiamonds => trump.isTrump(c),
      StrengthStage.mixed => true,
      StrengthStage.trumpShowdown => trump.isTrump(c),
    };
    bool isAsked(Card a, Card b) => switch (stage) {
      StrengthStage.sevenOfDiamonds => a == seven || b == seven,
      StrengthStage.trumpShowdown =>
        (trump.trumpRank(a)! - trump.trumpRank(b)!).abs() <= 2,
      _ => true,
    };
    final pool = config.deckComposition.cards.where(inPool).toList();
    final pairs = [
      for (var i = 0; i < pool.length; i++)
        for (var j = i + 1; j < pool.length; j++)
          if (judge.stronger(pool[i], pool[j]) != null &&
              isAsked(pool[i], pool[j]))
            _shuffledPair(shuffler, pool[i], pool[j]),
    ];
    return PairDrill(shuffler.shuffle(pairs).take(12).toList(), judge);
  }

  (Card, Card) _shuffledPair(IShuffler shuffler, Card a, Card b) {
    final both = shuffler.shuffle([a, b]);
    return (both[0], both[1]);
  }

  @override
  IFollowDrill follow(GameConfig config, IShuffler shuffler, {int count = 10}) {
    final trump = TrumpEvaluator(config.trumpOrder);
    return FollowDrill(
      FollowQuestionMaker(
        config.deckComposition.cards,
        FollowSuitRules(trump),
        trump,
        HandSorter(trump),
        shuffler,
      ),
      count,
    );
  }

  @override
  ITrickDrill trick(GameConfig config, IShuffler shuffler, {int count = 10}) {
    final trump = TrumpEvaluator(config.trumpOrder);
    return TrickDrill(
      TrickQuestionMaker(
        config.deckComposition.cards,
        FollowSuitRules(trump),
        TrickResolver(trump),
        trump,
        shuffler,
      ),
      count,
    );
  }

  @override
  IPointsDrill points(GameConfig config, IShuffler shuffler) => PointsDrill(
    shuffler.shuffle(config.deckComposition.cards),
    TrumpEvaluator(config.trumpOrder),
  );

  @override
  IStarRater agreementRater(int allowed) => AgreementRater(allowed);

  @override
  IChoiceDrill choice(
    GameConfig config,
    IShuffler shuffler,
    ChoiceLesson lesson, {
    int count = 10,
  }) => ChoiceDrill(_maker(config, shuffler, lesson), count);

  IChoiceQuestionMaker _maker(
    GameConfig config,
    IShuffler shuffler,
    ChoiceLesson lesson,
  ) {
    final deck = config.deckComposition.cards;
    final trump = TrumpEvaluator(config.trumpOrder);
    final counter = PickCounter(config, trump);
    final judge = BuryJudge(config, trump, counter);
    final sorter = HandSorter(trump);
    final rules = FastRules(config, trump);
    final simulator = HandSimulator(
      deck,
      FollowSuitRules(trump),
      TrickResolver(trump),
      sorter,
      shuffler,
    );
    BuryQuestionMaker bury({required bool isClose}) => BuryQuestionMaker(
      deck,
      config.partnerCard,
      counter,
      judge,
      trump,
      sorter,
      shuffler,
      isClose: isClose,
    );
    return switch (lesson) {
      ChoiceLesson.buryBasic => bury(isClose: false),
      ChoiceLesson.buryClose => bury(isClose: true),
      ChoiceLesson.partnerRules => PartnerRulesQuestionMaker(
        deck,
        config.partnerCard,
        config.loneMultiplier,
        rules,
        judge,
        sorter,
        shuffler,
      ),
      ChoiceLesson.count => CountQuestionMaker(
        deck,
        config.partnerCard,
        counter,
        sorter,
        shuffler,
      ),
      ChoiceLesson.pickFast => PickFastQuestionMaker(
        deck,
        config.partnerCard,
        rules,
        counter,
        sorter,
        shuffler,
      ),
      ChoiceLesson.cardValues => CardValueQuestionMaker(
        deck,
        config.partnerCard,
        counter,
        shuffler,
      ),
      ChoiceLesson.pickCount => PickCountQuestionMaker(
        deck,
        config.partnerCard,
        counter,
        sorter,
        shuffler,
      ),
      ChoiceLesson.timidTable => TimidTableQuestionMaker(
        deck,
        config.partnerCard,
        counter,
        sorter,
        shuffler,
      ),
      ChoiceLesson.chop => ChopQuestionMaker(
        deck,
        config.partnerCard,
        counter,
        judge,
        sorter,
        shuffler,
      ),
      ChoiceLesson.trickPoints => TrickPointsQuestionMaker(
        simulator,
        trump,
        shuffler,
        config.deckComposition.cards,
      ),
      ChoiceLesson.trumpCount => TrumpCountQuestionMaker(
        simulator,
        trump,
        config.trumpOrder.length,
        shuffler,
      ),
      ChoiceLesson.partnerFind => PartnerFindQuestionMaker(
        simulator,
        trump,
        config.partnerCard,
        shuffler,
      ),
      ChoiceLesson.leading => LeadQuestionMaker(deck, trump, sorter, shuffler),
      ChoiceLesson.schmear => SchmearQuestionMaker(
        deck,
        trump,
        sorter,
        shuffler,
      ),
      ChoiceLesson.steal => StealQuestionMaker(
        deck,
        config.partnerCard,
        trump,
        rules,
        counter,
        sorter,
        shuffler,
      ),
      ChoiceLesson.doubles => DoublesQuestionMaker(config.seatCount, shuffler),
      ChoiceLesson.leaster => LeasterQuestionMaker(
        simulator,
        trump,
        config.isLeasterTricklessWinAllowed,
      ),
      ChoiceLesson.scoringPerDefender ||
      ChoiceLesson.scoringTwoVsTwo ||
      ChoiceLesson.scoringAlone ||
      ChoiceLesson.scoringDoubles ||
      ChoiceLesson.scoringNoTrick => ScoringQuestionMaker(
        HandSettlement(config, trump),
        scoringStages[lesson]!,
        shuffler,
      ),
    };
  }

  @override
  IStarRater starRater(Duration limit) => StarRater(limit);
}
