import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';

/// Explains who the game is waiting for, when it is not the viewer.
abstract interface class IWaitingNotice {
  /// Null when there is nothing worth saying.
  String? describe(PlayerViewDto view, List<TableSeatDto> seats);
}
