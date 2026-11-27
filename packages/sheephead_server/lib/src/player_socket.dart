import 'dart:async';
import 'dart:convert';

import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import 'game_table.interface.dart';
import 'seat.dto.dart';

/// One player's live connection to a table. It pushes the player's own view
/// on connect and after every state the game moves through, and turns the
/// player's messages into commands for their seat — never anyone else's.
class PlayerSocket implements IGameObserver {
  PlayerSocket(this._channel, this._table, this._seat, this._codec) {
    _table.connect(_seat.value, _channel.sink.close);
    _table.session.addObserver(this);
    _sendView();
    _seatWatch = _table.seatChanges.listen((_) => _sendSeats());
    _sendSeats();
    _channel.stream.listen(
      (message) => _receive(message),
      onDone: _closed,
      onError: (Object _) => _closed(),
    );
  }

  final WebSocketChannel _channel;
  final IGameTable _table;
  final PlayerId _seat;
  final IProtocolCodec _codec;
  late final StreamSubscription<void> _seatWatch;

  void _closed() {
    _table.session.removeObserver(this);
    _seatWatch.cancel();
    _table.disconnect(_seat.value, _channel.sink.close);
  }

  void _sendSeats() => _send({
    'type': 'seats',
    'seats': _codec.encodeSeats([
      for (final (index, seat) in _table.seats.indexed)
        TableSeatDto(
          seat: index,
          kind: switch (seat.kind) {
            SeatKind.open => TableSeatKind.open,
            SeatKind.human => TableSeatKind.human,
            SeatKind.ai => TableSeatKind.ai,
          },
          name: seat.name,
          isConnected: seat.isConnected,
        ),
    ]),
  });

  @override
  void onChanged() => _sendView();

  void _sendView() => _send({
    'type': 'view',
    'view': _codec.encodeView(_table.session.viewFor(_seat)),
  });

  void _receive(Object? message) {
    Object? json;
    try {
      json = jsonDecode(message is String ? message : '');
    } on FormatException {
      return _error('Messages must be JSON.');
    }
    if (json is Map<String, Object?> && json['type'] == 'seatAi') {
      final seat = json['seat'];
      if (seat is! int) return _error('seatAi needs a seat number.');
      final result = _table.seatAi(_seat.value, seat);
      return _send({
        'type': 'result',
        'id': json['id'],
        'result': _codec.encodeResult(result),
      });
    }
    if (json is! Map<String, Object?> || json['type'] != 'command') {
      return _error('Expected {"type": "command", "id": …, "command": …}.');
    }
    final id = json['id'];
    final command = _codec.decodeCommand(json['command'], _seat);
    if (command == null) return _error('Unrecognized command.', id: id);
    // Views caused by the command go out during submit, before the result.
    final result = _table.submit(_seat.value, command);
    _send({'type': 'result', 'id': id, 'result': _codec.encodeResult(result)});
  }

  void _error(String message, {Object? id}) =>
      _send({'type': 'error', 'id': ?id, 'message': message});

  void _send(Map<String, Object?> message) =>
      _channel.sink.add(jsonEncode(message));
}
