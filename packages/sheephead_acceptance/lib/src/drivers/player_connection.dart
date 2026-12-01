import 'dart:async';
import 'dart:convert';

import 'package:web_socket_channel/web_socket_channel.dart';

/// One player's live WebSocket. Keeps every raw message it receives, in
/// order, so specs can inspect exactly what went over the wire.
class PlayerConnection {
  PlayerConnection(this._channel) {
    _channel.stream.listen(
      (message) {
        final text = message as String;
        raw.add(text);
        _changes.add(null);
      },
      onDone: () {
        isClosed = true;
        _changes.add(null);
      },
    );
  }

  final WebSocketChannel _channel;
  final _changes = StreamController<void>.broadcast();
  int _nextId = 1;

  /// Every message received, exactly as sent.
  final List<String> raw = [];
  bool isClosed = false;

  /// Fires after every message (and when the socket closes).
  Stream<void> get changes => _changes.stream;

  List<Map<String, Object?>> get messages => [
    for (final text in raw)
      if (_tryDecode(text) case final Map<String, Object?> message) message,
  ];

  /// Sends a command and returns the id the server will answer with.
  int sendCommand(Map<String, Object?> command) {
    final id = _nextId++;
    sendRaw(jsonEncode({'type': 'command', 'id': id, 'command': command}));
    return id;
  }

  /// Asks for a computer player in [seat]; returns the id of the answer.
  int sendSeatAi(int seat) {
    final id = _nextId++;
    sendRaw(jsonEncode({'type': 'seatAi', 'id': id, 'seat': seat}));
    return id;
  }

  /// Asks the computer to play this seat ([on]) or hands it back; returns
  /// the id of the answer.
  int sendAutopilot({required bool on}) {
    final id = _nextId++;
    sendRaw(jsonEncode({'type': 'autopilot', 'id': id, 'on': on}));
    return id;
  }

  /// Asks for more time on this player's current decision; returns the id
  /// of the answer.
  int sendMoreTime() {
    final id = _nextId++;
    sendRaw(jsonEncode({'type': 'moreTime', 'id': id}));
    return id;
  }

  void sendRaw(String text) => _channel.sink.add(text);

  Future<void> close() => _channel.sink.close();

  static Object? _tryDecode(String text) {
    try {
      return jsonDecode(text);
    } on FormatException {
      return null;
    }
  }
}
