import 'dart:async';

import 'stall_report.interface.dart';
import 'turn_expiry.interface.dart';

/// At a human ranked table nobody moves for a player out of time: their
/// seat is reported as stalling instead (Epic K.7c).
class StallReport implements ITurnExpiry, IStallReport {
  final _stalled = StreamController<int>.broadcast(sync: true);

  @override
  Stream<int> get stalled => _stalled.stream;

  @override
  void expire(int seat) => _stalled.add(seat);
}
