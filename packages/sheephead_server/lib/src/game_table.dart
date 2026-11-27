import 'dart:async';

import 'package:sheephead_engine/sheephead_engine.dart';

import 'ai_seater.interface.dart';
import 'game_table.interface.dart';
import 'seat.dto.dart';
import 'table_journal.interface.dart';
import 'token_source.interface.dart';

class GameTable implements IGameTable {
  GameTable(
    this.code,
    this.session,
    this._tokens,
    this._journal,
    this._aiSeater,
    List<SeatDto> seats, {
    Map<String, int> seatByToken = const {},
  }) : _seats = List.of(seats),
       _seatByToken = Map.of(seatByToken);

  @override
  final String code;
  @override
  final IGameSession session;
  final ITokenSource _tokens;
  final ITableJournal _journal;
  final IAiSeater _aiSeater;
  final List<SeatDto> _seats;
  final Map<String, int> _seatByToken;
  final Map<int, void Function()> _closeBySeat = {};
  final _changes = StreamController<void>.broadcast(sync: true);

  @override
  List<SeatDto> get seats => List.unmodifiable([
    for (final (index, seat) in _seats.indexed)
      SeatDto(
        kind: seat.kind,
        name: seat.name,
        isConnected:
            seat.kind == SeatKind.ai || _closeBySeat.containsKey(index),
      ),
  ]);

  @override
  Stream<void> get seatChanges => _changes.stream;

  @override
  JoinResult join(String name) {
    final seat = _seats.indexWhere((s) => s.kind == SeatKind.open);
    if (seat < 0) return const TableFull();
    _seats[seat] = SeatDto(kind: SeatKind.human, name: name);
    final token = _tokens.token();
    _seatByToken[token] = seat;
    _journal.recordJoin(seat, name, token);
    _changes.add(null);
    return Joined(seat: seat, token: token);
  }

  @override
  int? seatFor(String token) => _seatByToken[token];

  @override
  void connect(int seat, void Function() close) {
    _closeBySeat[seat]?.call();
    _closeBySeat[seat] = close;
    _changes.add(null);
  }

  @override
  void disconnect(int seat, void Function() close) {
    if (_closeBySeat[seat] != close) return;
    _closeBySeat.remove(seat);
    _changes.add(null);
  }

  @override
  CommandResultDto seatAi(int bySeat, int seat) {
    if (seat < 0 || seat >= _seats.length) {
      return Rejected('There is no seat $seat.');
    }
    final current = _seats[seat];
    final isFree =
        current.kind == SeatKind.open ||
        (current.kind == SeatKind.human && !_closeBySeat.containsKey(seat));
    if (!isFree) {
      return const Rejected('That seat is taken by someone who is connected.');
    }
    // Whoever had the seat can no longer reconnect to it.
    _seatByToken.removeWhere((_, s) => s == seat);
    _seats[seat] = SeatDto(kind: SeatKind.ai, name: AiKind.rules.name);
    _journal.recordAi(seat, AiKind.rules);
    _aiSeater.seat(seat, AiKind.rules);
    _changes.add(null);
    return const Accepted();
  }

  @override
  CommandResultDto submit(int seat, CommandDto command) {
    final result = session.submit(command);
    if (result is Accepted) _journal.recordCommand(seat, command);
    return result;
  }

  @override
  void forget() => _journal.discard();
}
