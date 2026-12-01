import 'package:sheephead_engine/sheephead_engine.dart';

import 'table_seat.dto.dart';
import 'turn_clock.dto.dart';

/// Converts the engine's boundary types to and from JSON-ready maps. Every
/// decode returns null for input it cannot read — malformed data from the
/// network is an ordinary event, never a crash.
abstract interface class IProtocolCodec {
  String encodeCard(Card card);
  Card? decodeCard(Object? json);

  /// A command on the wire names no player.
  Map<String, Object?> encodeCommand(CommandDto command);

  /// [seat] is the player the server knows is sending, so a client can never
  /// act in someone else's seat.
  CommandDto? decodeCommand(Object? json, PlayerId seat);

  Map<String, Object?> encodeResult(CommandResultDto result);
  CommandResultDto? decodeResult(Object? json);

  Map<String, Object?> encodeView(PlayerViewDto view);
  PlayerViewDto? decodeView(Object? json);

  List<Map<String, Object?>> encodeSeats(List<TableSeatDto> seats);
  List<TableSeatDto>? decodeSeats(Object? json);

  /// The decision being timed, or null when none is.
  Map<String, Object?>? encodeTurnClock(TurnClockDto? clock);
  TurnClockDto? decodeTurnClock(Object? json);
}
