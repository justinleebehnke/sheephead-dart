import 'dart:async';
import 'dart:convert';

import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';

import 'game_client.interface.dart';
import 'game_socket.interface.dart';

/// A seat at a table on the server. Reconnects by itself when the
/// connection drops; the server greets every connection with the table as
/// it stands.
class RemoteGameClient implements IGameClient {
  RemoteGameClient(
    IGameSocket socket,
    this._connector,
    this._codec, {
    required PlayerViewDto firstView,
    this.retryDelay = const Duration(seconds: 1),
  }) : _view = firstView {
    _attach(socket);
  }

  final ISocketConnector _connector;
  final IProtocolCodec _codec;
  final Duration retryDelay;
  final _views = StreamController<PlayerViewDto>.broadcast(sync: true);
  final _status = StreamController<String?>.broadcast(sync: true);
  final Map<int, Completer<CommandResultDto>> _pending = {};
  IGameSocket? _socket;
  PlayerViewDto _view;
  int _nextId = 1;
  bool _isClosed = false;

  @override
  PlayerViewDto get view => _view;

  @override
  Stream<PlayerViewDto> get views => _views.stream;

  @override
  Stream<String?> get status => _status.stream;

  final _seats = StreamController<List<TableSeatDto>>.broadcast(sync: true);

  @override
  Stream<List<TableSeatDto>> get seats => _seats.stream;

  final _observers = StreamController<List<String>>.broadcast(sync: true);
  final _turnClock = StreamController<TurnClockDto?>.broadcast(sync: true);

  @override
  Stream<TurnClockDto?> get turnClock => _turnClock.stream;

  @override
  Future<CommandResultDto> askMoreTime() =>
      _request((id) => {'type': 'moreTime', 'id': id});

  @override
  Stream<List<String>> get observers => _observers.stream;

  @override
  Future<CommandResultDto> seatAi(int seat) =>
      _request((id) => {'type': 'seatAi', 'id': id, 'seat': seat});

  @override
  Future<CommandResultDto> setAutopilot({required bool on}) =>
      _request((id) => {'type': 'autopilot', 'id': id, 'on': on});

  @override
  Future<CommandResultDto> submit(CommandDto command) => _request(
    (id) => {
      'type': 'command',
      'id': id,
      'command': _codec.encodeCommand(command),
    },
  );

  Future<CommandResultDto> _request(
    Map<String, Object?> Function(int id) message,
  ) {
    final socket = _socket;
    if (socket == null) {
      return Future.value(const Rejected('Reconnecting — try again shortly.'));
    }
    final id = _nextId++;
    final answer = _pending[id] = Completer<CommandResultDto>();
    socket.send(jsonEncode(message(id)));
    return answer.future;
  }

  @override
  void close() {
    _isClosed = true;
    _socket?.close();
  }

  void _attach(IGameSocket socket) {
    _socket = socket;
    socket.messages.listen(_receive, onDone: _dropped, onError: (Object _) {});
  }

  Future<void> _dropped() async {
    _socket = null;
    for (final answer in _pending.values) {
      answer.complete(const Rejected('Connection lost.'));
    }
    _pending.clear();
    while (!_isClosed) {
      _status.add('Connection lost — reconnecting…');
      await Future<void>.delayed(retryDelay);
      if (_isClosed) return;
      try {
        _attach(await _connector.connect());
        _status.add(null);
        return;
      } on Object {
        // Not back yet.
      }
    }
  }

  void _receive(Object? message) {
    final Object? json;
    try {
      json = jsonDecode(message is String ? message : '');
    } on FormatException {
      return;
    }
    if (json is! Map<String, Object?>) return;
    switch (json['type']) {
      case 'view':
        final view = _codec.decodeView(json['view']);
        if (view == null) return;
        _view = view;
        _views.add(view);
      case 'seats':
        final seats = _codec.decodeSeats(json['seats']);
        if (seats != null) _seats.add(seats);
      case 'turnClock':
        _turnClock.add(_codec.decodeTurnClock(json['clock']));
      case 'ended':
        final reason = json['reason'];
        _status.add(reason is String ? reason : 'This match has ended.');
      case 'observers':
        final names = json['names'];
        if (names is List) _observers.add([for (final n in names) '$n']);
      case 'result':
        _pending
            .remove(json['id'])
            ?.complete(
              _codec.decodeResult(json['result']) ??
                  const Rejected('Unreadable answer from the server.'),
            );
      case 'error':
        _pending.remove(json['id'])?.complete(Rejected('${json['message']}'));
    }
  }
}
