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
  /// or null if refused: an unknown scenario or an opinion that is not one
  /// of the choices. A player may answer a scenario again on second
  /// thought; every answer is kept, a later one marked as a revision.
  ScenarioDto? answer(String email, ScenarioAnswerDto answer);

  /// The player's latest answer to each scenario they answered, newest
  /// first.
  List<MyScenarioAnswerDto> mine(String email);

  /// Every answer, if [token] is the maintainer's; otherwise null.
  List<Map<String, Object?>>? answers(String token);
}
