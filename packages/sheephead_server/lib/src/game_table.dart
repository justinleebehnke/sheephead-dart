import 'package:sheephead_engine/sheephead_engine.dart';

import 'game_table.interface.dart';
import 'seat.dto.dart';
import 'token_source.interface.dart';

class GameTable implements IGameTable {
  GameTable(this.code, this.session, this._tokens, List<SeatDto> seats)
    : _seats = List.of(seats);

  @override
  final String code;
  @override
  final IGameSession session;
  final ITokenSource _tokens;
  final List<SeatDto> _seats;
  final Map<String, int> _seatByToken = {};

  @override
  List<SeatDto> get seats => List.unmodifiable(_seats);

  @override
  JoinResult join(String name) {
    final seat = _seats.indexWhere((s) => s.kind == SeatKind.open);
    if (seat < 0) return const TableFull();
    _seats[seat] = SeatDto(kind: SeatKind.human, name: name);
    final token = _tokens.token();
    _seatByToken[token] = seat;
    return Joined(seat: seat, token: token);
  }

  @override
  int? seatFor(String token) => _seatByToken[token];
}
