import '../card.dart';
import '../game_config.dart';
import '../shuffler.interface.dart';
import '../trump_evaluator.dart';
import '../follow_suit_rules.dart';
import 'follow_drill.dart';
import 'follow_drill.interface.dart';
import 'follow_question_maker.dart';
import '../trick_resolver.dart';
import '../ai/principles/pick_counter.dart';
import 'agreement_rater.dart';
import 'pair_drill.dart';
import 'pick_drill.dart';
import 'pick_drill.interface.dart';
import 'pick_question.dart';
import 'pick_question_maker.dart';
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
  IPickDrill pick(
    GameConfig config,
    IShuffler shuffler,
    PickLevel level, {
    int count = 10,
  }) => PickDrill(
    PickQuestionMaker(
      config.deckComposition.cards,
      PickCounter(config, TrumpEvaluator(config.trumpOrder)),
      shuffler,
    ),
    level,
    count,
  );

  @override
  IStarRater agreementRater(int allowed) => AgreementRater(allowed);

  @override
  IStarRater starRater(Duration limit) => StarRater(limit);
}
