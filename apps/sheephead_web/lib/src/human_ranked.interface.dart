import 'daily_match.dto.dart';
import 'human_ranked.dto.dart';

/// The server's human ranked matches (Epic K.7): 80 hands, people only.
abstract interface class IHumanRanked {
  /// Opens a match of [seats] (4 or 5) with the player seated; null if the
  /// server refuses or can't be asked.
  Future<DailyTicketDto?> open(String session, {required int seats});

  /// A seat at the match [code]: the next open one, or the player's own;
  /// null if the server refuses or can't be asked.
  Future<DailyTicketDto?> join(String session, String code);

  /// The code of the player's unfinished match; null for none, or if the
  /// server refuses or can't be asked.
  Future<String?> current(String session);

  /// Players by their human rating; null if the server refuses or can't
  /// be asked.
  Future<List<HumanStandingRowDto>?> standings(String session);
}
