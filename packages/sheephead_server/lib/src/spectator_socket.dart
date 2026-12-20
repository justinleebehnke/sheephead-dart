import 'dart:async';
import 'dart:convert';

import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import 'game_table.interface.dart';
import 'table_messages.dart';

/// An observer's live connection: the whole table face up after every state
/// the game moves through. An observer never plays; anything they send is
/// answered with a rejection.
class SpectatorSocket implements IGameObserver {
  SpectatorSocket(
    this._channel,
    this._table,
    this._token,
    this._codec,
    this._messages,
  ) {
    _table.connectObserver(_token, _channel.sink.close);
    _table.session.addObserver(this);
    _sendView();
    _tableWatch = _table.seatChanges.listen((_) => _sendTable());
    _sendTable();
    _clockWatch = _table.turnClockChanges.listen(
      (_) => _send(_messages.turnClock(_table)),
    );
    _send(_messages.turnClock(_table));
    _channel.stream.listen(
      _receive,
      onDone: _closed,
      onError: (Object _) => _closed(),
    );
  }

  final WebSocketChannel _channel;
  final IGameTable _table;
  final String _token;
  final IProtocolCodec _codec;
  final TableMessages _messages;
  late final StreamSubscription<void> _clockWatch;
  late final StreamSubscription<void> _tableWatch;

  void _closed() {
    _table.session.removeObserver(this);
    _clockWatch.cancel();
    _tableWatch.cancel();
    _table.disconnectObserver(_token, _channel.sink.close);
  }

  @override
  void onChanged() => _sendView();

  void _sendView() => _send({
    'type': 'view',
    'view': _codec.encodeView(_table.session.spectatorView()),
  });

  void _sendTable() {
    _send(_messages.seats(_table));
    _send(_messages.observers(_table));
    if (_table.isEndedEarly) _send(_messages.ended());
  }

  void _receive(Object? message) {
    Object? id;
    try {
      final json = jsonDecode(message is String ? message : '');
      if (json is Map<String, Object?>) id = json['id'];
    } on FormatException {
      // Answered below like anything else an observer sends.
    }
    _send({
      'type': 'result',
      'id': id,
      'result': _codec.encodeResult(
        const Rejected('Observers watch the table; they cannot play.'),
      ),
    });
  }

  void _send(Map<String, Object?> message) =>
      _channel.sink.add(jsonEncode(message));
}
