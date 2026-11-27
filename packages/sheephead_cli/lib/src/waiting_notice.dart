import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';

import 'waiting_notice.interface.dart';

class WaitingNotice implements IWaitingNotice {
  const WaitingNotice();

  @override
  String? describe(PlayerViewDto view, List<TableSeatDto> seats) {
    if (view.isMyTurnToAct) return null;
    final acting = view.opponents.where((o) => o.isToAct).firstOrNull;
    if (acting == null) return null;
    final number = acting.id.value;
    final seat = seats.where((s) => s.seat == number).firstOrNull;
    if (seat == null) return null;
    final offer = 'Type /ai $number to seat a computer player there.';
    return switch (seat.kind) {
      TableSeatKind.ai => null,
      TableSeatKind.open =>
        'Waiting for Player $number — nobody has joined that seat. $offer',
      TableSeatKind.human when !seat.isConnected =>
        '${seat.name} (Player $number) is disconnected. $offer',
      TableSeatKind.human => 'Waiting for ${seat.name} (Player $number)…',
    };
  }
}
