import '../phase_view.dto.dart';
import '../player_view.dto.dart';
import 'advice.dto.dart';
import 'advisor.interface.dart';

/// Routes a view to the advisor for the decision its phase calls for.
class PhaseAdvisor implements IAdvisor {
  const PhaseAdvisor({
    required IAdvisor pick,
    required IAdvisor bury,
    required IAdvisor steal,
    required IAdvisor play,
  }) : _pick = pick,
       _bury = bury,
       _steal = steal,
       _play = play;

  final IAdvisor _pick;
  final IAdvisor _bury;
  final IAdvisor _steal;
  final IAdvisor _play;

  @override
  AdviceDto? advise(PlayerViewDto view) {
    if (!view.isMyTurnToAct) return null;
    return switch (view.phase) {
      PickPhaseViewDto() => _pick.advise(view),
      BuryPhaseViewDto() => _bury.advise(view),
      StealPhaseViewDto() => _steal.advise(view),
      TrickPlayPhaseViewDto() => _play.advise(view),
      AllPassPhaseViewDto() ||
      TrickResultPhaseViewDto() ||
      HandResultPhaseViewDto() ||
      LeasterResultPhaseViewDto() ||
      GameResultPhaseViewDto() => null,
    };
  }
}
