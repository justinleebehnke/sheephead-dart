import '../../command.dto.dart';
import '../../player_id.dart';
import '../advice.dto.dart';
import 'thought_result.dto.dart';
import 'thought_writer.interface.dart';

/// Says what was found and how sure it is, not why: the playing out gives
/// numbers, never reasons.
class ThoughtWriter implements IThoughtWriter {
  const ThoughtWriter();

  @override
  AdviceDto write(
    PlayerId player,
    ThoughtResultDto result, {
    required bool isHint,
  }) {
    final best = 'the ${result.best.label}';
    final rival = result.rival;
    final deals = '${result.deals} ${result.deals == 1 ? 'way' : 'ways'}';
    return AdviceDto(
      command: PlayCardCommandDto(playerId: player, card: result.best),
      summary: rival != null && result.isClose
          ? 'Close call: $best or the ${rival.label}'
          : 'Play $best',
      reasons: [
        'I played the hand out $deals, dealing the cards you can\'t see '
            'differently each time.',
        if (rival != null)
          result.isClose
              ? 'These two came out too close to call.'
              : '${best[0].toUpperCase()}${best.substring(1)} came out '
                    '${result.pointsAhead.toStringAsFixed(1)} points a hand '
                    'ahead of ${isHint ? 'the next best card' : 'the hint'}, '
                    'the ${rival.label}.',
      ],
    );
  }
}
