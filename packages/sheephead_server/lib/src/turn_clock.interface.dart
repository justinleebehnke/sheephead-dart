import 'package:sheephead_protocol/sheephead_protocol.dart';

/// Times each decision at a table with a turn timer.
abstract interface class ITurnClock {
  /// The game came to rest on a decision by [seat]; null when nobody timed
  /// has to act. Each call starts that decision's time afresh.
  void rest(int? seat);

  /// [seat] asks for more time. True when granted: it is their decision
  /// and they have not had more time on it yet.
  bool extend(int seat);

  /// The decision being timed, or null.
  TurnClockDto? get state;
}
