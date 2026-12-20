import 'package:sheephead_protocol/sheephead_protocol.dart';

/// Looks back over a daily hand the player has finished.
abstract interface class IHandReview {
  /// The decisions that cost the player most, in hindsight, each as the
  /// wire tells it: `{played, ai, points, inHindsight, summary, reasons,
  /// trick, table}`: `trick` from 1 (0 when not a card), `table` the cards
  /// already played to it.
  /// [moves] are the player's own, as the wire writes commands.
  List<Map<String, Object?>> costlyMoments(
    DailyHandDto hand,
    List<Object?> moves,
  );
}
