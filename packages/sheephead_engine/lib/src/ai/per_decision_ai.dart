import '../command.dto.dart';
import '../player_view.dto.dart';
import 'sheephead_ai.interface.dart';

/// Leaves each kind of decision to its own AI.
class PerDecisionAi implements ISheepheadAi {
  const PerDecisionAi({
    required ISheepheadAi pick,
    required ISheepheadAi bury,
    required ISheepheadAi steal,
    required ISheepheadAi play,
  }) : _pick = pick,
       _bury = bury,
       _steal = steal,
       _play = play;

  final ISheepheadAi _pick;
  final ISheepheadAi _bury;
  final ISheepheadAi _steal;
  final ISheepheadAi _play;

  @override
  CommandDto decidePick(PlayerViewDto view) => _pick.decidePick(view);

  @override
  CommandDto decideBury(PlayerViewDto view) => _bury.decideBury(view);

  @override
  CommandDto declareSteal(PlayerViewDto view) => _steal.declareSteal(view);

  @override
  CommandDto decidePlay(PlayerViewDto view) => _play.decidePlay(view);
}
