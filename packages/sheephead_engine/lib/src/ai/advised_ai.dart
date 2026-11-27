import '../command.dto.dart';
import '../player_view.dto.dart';
import 'advisor.interface.dart';
import 'sheephead_ai.interface.dart';

/// An AI that simply does what its advisors recommend — the very advice a
/// human can ask for as a hint.
class AdvisedAi implements ISheepheadAi {
  const AdvisedAi({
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
  CommandDto decidePick(PlayerViewDto view) => _pick.advise(view)!.command;

  @override
  CommandDto decideBury(PlayerViewDto view) => _bury.advise(view)!.command;

  @override
  CommandDto declareSteal(PlayerViewDto view) => _steal.advise(view)!.command;

  @override
  CommandDto decidePlay(PlayerViewDto view) => _play.advise(view)!.command;
}
