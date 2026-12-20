import 'human_standing_row.dto.dart';

/// What a player gets on opening or joining a human ranked match.
sealed class HumanRankedResult {
  const HumanRankedResult();
}

/// Seated at the match's table.
final class HumanRankedSeat extends HumanRankedResult {
  const HumanRankedSeat({
    required this.code,
    required this.token,
    required this.seat,
  });
  final String code;
  final String token;
  final int seat;
}

/// No human ranked match has that code.
final class NoSuchHumanRanked extends HumanRankedResult {
  const NoSuchHumanRanked();
}

/// Every seat at the match is taken.
final class HumanRankedFull extends HumanRankedResult {
  const HumanRankedFull();
}

/// The server holds as many tables as it is allowed.
final class HumanRankedTablesFull extends HumanRankedResult {
  const HumanRankedTablesFull();
}

/// Human ranked matches (Epic K.7): 80 hands at a table for people only,
/// opened by one signed-in player and joined by others with its code.
abstract interface class IHumanRankedTables {
  /// Opens a match of [seats] (4 or 5) and seats [email], shown as [name].
  HumanRankedResult open(String email, String name, {required int seats});

  /// Seats [email], shown as [name], at the match [code]: in the next open
  /// seat, or back in their own if they already sit there.
  HumanRankedResult join(String email, String name, String code);

  /// The code of [email]'s latest match that is not over yet, or null.
  String? current(String email);

  /// Players by their human rating, highest first: the top ten, and
  /// [email] with those either side. Ties share a place.
  List<HumanStandingRowDto> standings(String email);
}
