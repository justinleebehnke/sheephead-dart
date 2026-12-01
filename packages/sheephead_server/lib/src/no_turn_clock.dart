import 'package:sheephead_protocol/sheephead_protocol.dart';

import 'turn_clock.interface.dart';

/// A table without a turn timer.
class NoTurnClock implements ITurnClock {
  const NoTurnClock();

  @override
  void rest(int? seat) {}

  @override
  bool extend(int seat) => false;

  @override
  TurnClockDto? get state => null;
}
