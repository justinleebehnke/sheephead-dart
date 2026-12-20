import 'package:sheephead_protocol/sheephead_protocol.dart';

import 'game_table.interface.dart';
import 'seat.dto.dart';

/// The table-wide messages every connection is sent: who sits where, who
/// is watching, and that the match has ended early, if it has.
class TableMessages {
  const TableMessages(this._codec);

  final IProtocolCodec _codec;

  Map<String, Object?> seats(IGameTable table) => {
    'type': 'seats',
    'seats': _codec.encodeSeats([
      for (final (index, seat) in table.seats.indexed)
        TableSeatDto(
          seat: index,
          kind: switch (seat.kind) {
            SeatKind.open => TableSeatKind.open,
            SeatKind.human => TableSeatKind.human,
            SeatKind.ai => TableSeatKind.ai,
          },
          name: seat.name,
          isConnected: seat.isConnected,
          isAutopilot: seat.isAutopilot,
        ),
    ]),
  };

  Map<String, Object?> turnClock(IGameTable table) => {
    'type': 'turnClock',
    'clock': _codec.encodeTurnClock(table.turnClock),
  };

  Map<String, Object?> observers(IGameTable table) => {
    'type': 'observers',
    'names': table.observers,
  };

  /// Sent once a human ranked match has ended because a player left.
  Map<String, Object?> ended() => {
    'type': 'ended',
    'reason': 'A player left or ran out of time, so this match has ended.',
  };
}
