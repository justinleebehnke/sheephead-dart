/// Moves ratings by how players placed against each other at one table.
abstract interface class IEloRater {
  /// The ratings after a match: [ratings] before, and each player's
  /// [places] (1 for first; tied players share a place), in seat order.
  List<double> rate(List<double> ratings, List<int> places);
}
