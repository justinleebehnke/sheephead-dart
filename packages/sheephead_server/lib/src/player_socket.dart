import 'dart:convert';

import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

/// One player's live connection to a table. It pushes the player's own view
/// on connect and after every state the game moves through, and turns the
/// player's messages into commands for their seat — never anyone else's.
class PlayerSocket implements IGameObserver {
  PlayerSocket(this._channel, this._session, this._seat, this._codec) {
    _session.addObserver(this);
    _sendView();
    _channel.stream.listen(
      (message) => _receive(message),
      onDone: () => _session.removeObserver(this),
      onError: (Object _) => _session.removeObserver(this),
    );
  }

  final WebSocketChannel _channel;
  final IGameSession _session;
  final PlayerId _seat;
  final IProtocolCodec _codec;

  @override
  void onChanged() => _sendView();

  void _sendView() => _send({
    'type': 'view',
    'view': _codec.encodeView(_session.viewFor(_seat)),
  });

  void _receive(Object? message) {
    Object? json;
    try {
      json = jsonDecode(message is String ? message : '');
    } on FormatException {
      return _error('Messages must be JSON.');
    }
    if (json is! Map<String, Object?> || json['type'] != 'command') {
      return _error('Expected {"type": "command", "id": …, "command": …}.');
    }
    final id = json['id'];
    final command = _codec.decodeCommand(json['command'], _seat);
    if (command == null) return _error('Unrecognized command.', id: id);
    // Views caused by the command go out during submit, before the result.
    final result = _session.submit(command);
    _send({'type': 'result', 'id': id, 'result': _codec.encodeResult(result)});
  }

  void _error(String message, {Object? id}) =>
      _send({'type': 'error', 'id': ?id, 'message': message});

  void _send(Map<String, Object?> message) =>
      _channel.sink.add(jsonEncode(message));
}
