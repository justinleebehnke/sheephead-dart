import 'package:sheephead_protocol/sheephead_protocol.dart';

import 'scenario_answer.dto.dart';

/// Keeps the scenarios the maintainer uploads for players to review, and
/// the players' answers.
abstract interface class IScenarioDesk {
  /// Keeps [json] if [token] is the maintainer's and it is a scenario file.
  /// Whether it was taken.
  bool upload(String token, Object? json);

  /// The next scenario for the player with [email] to review, or null when
  /// they have answered them all. Never one they have answered.
  ScenarioDto? next(String email);

  /// Keeps the player's [answer] and gives back the scenario it answers,
  /// or null if refused: an unknown scenario, an answer already given, or
  /// an opinion that is not one of the choices.
  ScenarioDto? answer(String email, ScenarioAnswerDto answer);

  /// Every answer, if [token] is the maintainer's; otherwise null.
  List<Map<String, Object?>>? answers(String token);
}
