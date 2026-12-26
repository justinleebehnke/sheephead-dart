import 'scoring_question_maker.dart';

/// The multiple-choice lessons of the training path (BACKLOG Epic C).
enum ChoiceLesson {
  pickFast,
  cardValues,
  pickCount,
  buryBasic,
  partnerRules,
  count,
  buryClose,
  chop,
  timidTable,
  trickPoints,
  trumpCount,
  partnerFind,
  leading,
  schmear,
  steal,
  doubles,
  leaster,
  scoringPerDefender,
  scoringTwoVsTwo,
  scoringAlone,
  scoringDoubles,
  scoringNoTrick,
}

/// The scoring stage a scoring lesson teaches.
const scoringStages = {
  ChoiceLesson.scoringPerDefender: ScoringStage.perDefender,
  ChoiceLesson.scoringTwoVsTwo: ScoringStage.twoVsTwo,
  ChoiceLesson.scoringAlone: ScoringStage.alone,
  ChoiceLesson.scoringDoubles: ScoringStage.doubles,
  ChoiceLesson.scoringNoTrick: ScoringStage.noTrick,
};
