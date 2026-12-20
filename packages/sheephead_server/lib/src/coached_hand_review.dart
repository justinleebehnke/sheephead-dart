import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';

import 'hand_review.interface.dart';

/// Reads the player's moves back into commands and asks the engine's
/// coach about the hand, played under the daily rules.
class CoachedHandReview implements IHandReview {
  const CoachedHandReview(this._coach, this._codec);

  final IHindsightCoach _coach;
  final IProtocolCodec _codec;

  @override
  List<Map<String, Object?>> costlyMoments(
    DailyHandDto hand,
    List<Object?> moves,
  ) {
    final seat = PlayerId(hand.seat);
    final commands = [
      for (final move in moves) _codec.decodeCommand(move, seat),
    ];
    if (commands.contains(null)) return const [];
    return [
      for (final moment in _coach.costlyMoments(
        GameConfig.daily(),
        hand.seed,
        hand.seat,
        commands.nonNulls.toList(),
      ))
        {
          'played': _codec.encodeCommand(moment.played),
          'ai': _codec.encodeCommand(moment.aiChoice),
          'points': moment.points,
          'inHindsight': moment.inHindsight,
          'summary': moment.summary,
          'reasons': moment.reasons,
          'trick': moment.trick,
          'table': [for (final c in moment.table) _codec.encodeCard(c)],
        },
    ];
  }
}
