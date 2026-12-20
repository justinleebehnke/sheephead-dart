import 'autopilots.interface.dart';
import 'turn_expiry.interface.dart';

/// At an ordinary timed table, the computer makes the one move.
class AutopilotTurnExpiry implements ITurnExpiry {
  const AutopilotTurnExpiry(this._autopilots);

  final IAutopilots _autopilots;

  @override
  void expire(int seat) => _autopilots.playOnce(seat);
}
