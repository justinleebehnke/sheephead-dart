import 'dart:async';

import 'turn_timers.interface.dart';

class DartTurnTimers implements ITurnTimers {
  const DartTurnTimers();

  @override
  void Function() after(Duration delay, void Function() fire) =>
      Timer(delay, fire).cancel;
}
