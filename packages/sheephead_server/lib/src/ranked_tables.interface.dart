import 'ranked_match.dto.dart';

/// What a player gets on asking to play their ranked match.
sealed class RankedPlayResult {
  const RankedPlayResult();
}

/// Seated at the table for their next hand.
final class RankedSeat extends RankedPlayResult {
  const RankedSeat({
    required this.code,
    required this.token,
    required this.seat,
    required this.hand,
  });
  final String code;
  final String token;
  final int seat;

  /// Which of the match's hands this is, from 1.
  final int hand;
}

/// The server holds as many tables as it is allowed.
final class RankedTablesFull extends RankedPlayResult {
  const RankedTablesFull();
}

/// Seats each player at their own tables for their ranked match.
abstract interface class IRankedTables {
  /// Seats the player at their next hand, back at the one they left, or at
  /// the first hand of a new match once the last is over.
  RankedPlayResult play(String email);

  /// The player's current (or just finished) match.
  RankedMatchDto match(String email);
}
