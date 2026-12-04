import 'package:sheephead_protocol/sheephead_protocol.dart';

/// A player's review of one scenario: what they would have done (the
/// command as the wire writes it), their [opinion] of the AI's choice
/// (`ai`: its choice is better, `mine`: theirs is, `unsure`, or `agree`
/// when they chose as the AI did)
/// and an optional [note] in their own words.
class ScenarioAnswerDto {
  const ScenarioAnswerDto({
    required this.seed,
    required this.decision,
    required this.choice,
    required this.opinion,
    required this.note,
  });

  final int seed;
  final int decision;
  final Map<String, Object?> choice;
  final String opinion;
  final String note;
}

/// A player's latest [answer] to a [scenario], given [at] (ISO 8601 UTC),
/// for them to watch the hand again and think again.
class MyScenarioAnswerDto {
  const MyScenarioAnswerDto({
    required this.scenario,
    required this.answer,
    required this.at,
  });

  final ScenarioDto scenario;
  final ScenarioAnswerDto answer;
  final String at;
}
