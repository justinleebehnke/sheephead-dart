import '../../command.dto.dart';
import '../../game_config.dart';
import 'hand_replay.dto.dart';
import 'hand_replayer.interface.dart';
import 'hindsight_coach.interface.dart';

/// Each decision where the player left the AI's line is replayed with the
/// AI's choice instead, the AI playing on from there. Those that would
/// have scored at least [_costly] more are costly moments: the costliest
/// [_most], biggest first.
class HindsightCoach implements IHindsightCoach {
  const HindsightCoach(this._replayer);

  final IHandReplayer _replayer;

  static const _costly = 2;
  static const _most = 3;

  @override
  List<CostlyMomentDto> costlyMoments(
    GameConfig config,
    int seed,
    int seat,
    List<CommandDto> moves,
  ) {
    final played = _replayer.replay(config, seed, seat, moves);
    final moments = [
      for (final (i, decision) in played.decisions.indexed)
        if (!decision.isAsAi)
          if (_replayer.replay(config, seed, seat, moves, switchAt: i).points
              case final inHindsight
              when inHindsight - played.points >= _costly)
            CostlyMomentDto(
              decision: i,
              played: decision.played,
              aiChoice: decision.aiChoice,
              points: played.points,
              inHindsight: inHindsight,
              summary: decision.summary,
              reasons: decision.reasons,
            ),
    ];
    moments.sort((a, b) => b.inHindsight.compareTo(a.inHindsight));
    return moments.take(_most).toList();
  }
}
