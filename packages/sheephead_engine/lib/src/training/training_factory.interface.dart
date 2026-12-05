import '../game_config.dart';
import '../shuffler.interface.dart';
import 'choice_drill.interface.dart';
import 'choice_lesson.dart';
import 'follow_drill.interface.dart';
import 'pair_drill.interface.dart';
import 'pick_drill.interface.dart';
import 'pick_question.dart';
import 'points_drill.interface.dart';
import 'trick_drill.interface.dart';
import 'star_rater.interface.dart';
import 'strength_stage.dart';
import 'trump_fail_drill.interface.dart';

/// Builds the training drills, graded by the same rules the game uses.
abstract interface class ITrainingFactory {
  /// The whole deck of [config], shuffled, to call trump or fail.
  ITrumpFailDrill trumpFail(GameConfig config, IShuffler shuffler);

  /// Up to 12 "which is stronger" pairs for [stage], each with an answer
  /// whatever was led.
  IPairDrill strength(
    GameConfig config,
    IShuffler shuffler,
    StrengthStage stage,
  );

  /// [count] "which cards may you play?" questions, every situation in
  /// the mix.
  IFollowDrill follow(GameConfig config, IShuffler shuffler, {int count});

  /// [count] finished tricks to name the winner of, every kind in the mix.
  ITrickDrill trick(GameConfig config, IShuffler shuffler, {int count});

  /// The whole deck of [config], shuffled, to value in points.
  IPointsDrill points(GameConfig config, IShuffler shuffler);

  /// [count] pairs of hands, to say which is the safer pick at [level],
  /// judged by the AI's count.
  IPickDrill pick(
    GameConfig config,
    IShuffler shuffler,
    PickLevel level, {
    int count,
  });

  /// Stars for agreeing with the AI, with no clock (for close calls).
  IStarRater agreementRater(int allowed);

  /// [count] questions of a multiple-choice [lesson].
  IChoiceDrill choice(
    GameConfig config,
    IShuffler shuffler,
    ChoiceLesson lesson, {
    int count,
  });

  IStarRater starRater(Duration limit);
}
