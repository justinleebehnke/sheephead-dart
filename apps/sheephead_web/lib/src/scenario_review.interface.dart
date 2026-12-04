import 'package:sheephead_engine/sheephead_engine.dart';

import 'scenario_review.dto.dart';

/// The server's scenarios for signed-in players to review.
abstract interface class IScenarioReview {
  /// The player's next scenario, or null when none is left (or the server
  /// refuses or can't be asked).
  Future<ScenarioTicketDto?> next(String session);

  /// Sends the player's review of [ticket]: what they chose, their
  /// [opinion] (`ai`, `mine`, `unsure` or `agree`) and [note]. What the
  /// AI's choice cost, or null if refused.
  Future<ScenarioOutcomeDto?> answer(
    String session,
    ScenarioTicketDto ticket, {
    required CommandDto choice,
    required String opinion,
    required String note,
  });

  /// The player's latest answer to each scenario they answered, newest
  /// first, to think again; null if the server refuses or can't be asked.
  /// Answering one again keeps the new answer beside the first.
  Future<List<AnsweredScenarioDto>?> mine(String session);
}
