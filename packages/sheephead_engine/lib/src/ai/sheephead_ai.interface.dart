import '../command.dto.dart';
import '../player_view.dto.dart';

/// A player's decision-maker. It sees only its own [PlayerViewDto] and
/// answers with the command to submit — the same contract a human client
/// works against.
abstract interface class ISheepheadAi {
  CommandDto decidePick(PlayerViewDto view);
  CommandDto decideBury(PlayerViewDto view);
  CommandDto declareSteal(PlayerViewDto view);
  CommandDto decidePlay(PlayerViewDto view);
}
