import 'package:sheephead_engine/sheephead_engine.dart';

/// Compares a player's move with the hint.
abstract interface class ISecondLook {
  /// Whether the hint, on this [view], would do something else than [move].
  /// A move as good as the hint's own (an equal card) does not stray.
  bool strays(CommandDto move, PlayerViewDto view);
}
