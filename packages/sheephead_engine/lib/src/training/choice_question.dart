import '../card.dart';

/// A row of cards shown with a question: a hand, a trick, the bury.
typedef CardRow = ({String label, List<Card> cards});

/// A multiple-choice question. Any option in [answers] is right (some
/// questions have more than one good answer); [why] explains the answer.
typedef ChoiceQuestion = ({
  List<CardRow> rows,
  String prompt,
  List<String> options,
  Set<int> answers,
  String why,
});
