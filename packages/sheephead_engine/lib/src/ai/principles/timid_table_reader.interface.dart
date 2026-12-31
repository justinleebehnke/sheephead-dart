import '../../player_view.dto.dart';

/// Judges, from what this game has shown everyone, how the others pick.
abstract interface class ITimidTableReader {
  /// Whether the others pass hands our AI would pick, so that a pass no
  /// longer means a weak hand.
  bool isTimid(PlayerViewDto view);
}
