import 'dart:async';
import 'dart:convert';

import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';

import 'game_client.interface.dart';
import 'game_socket.interface.dart';

/// A seat at a table on a server. Each view the server pushes is one
/// snapshot, announced to observers in the order it arrived. When the
/// connection drops it keeps trying to reconnect to the same seat; the
/// server greets each new connection with the table as it stands.
class RemoteGameClient implements IGameClient {
  RemoteGameClient(
    IGameSocket socket,
    this._connector,
    this._codec, {
    required PlayerViewDto firstView,
    Duration retryDelay = const Duration(seconds: 1),
  }) : _view = firstView,
       _retryDelay = retryDelay {
    _attach(socket);
  }

  final ISocketConnector _connector;
  final IProtocolCodec _codec;
  final Duration _retryDelay;
  IGameSocket? _socket;
  bool _isClosed = false;
  final List<IGameObserver> _observers = [];
  final Map<int, Completer<CommandResultDto>> _pending = {};
  PlayerViewDto _view;
  int _nextId = 1;
  List<TableSeatDto> _seats = const [];
  final _seatChanges = StreamController<void>.broadcast();

  @override
  List<TableSeatDto> get seats => _seats;

  @override
  Stream<void> get seatChanges => _seatChanges.stream;

  @override
  Future<CommandResultDto> seatAi(int seat) =>
      _request((id) => {'type': 'seatAi', 'id': id, 'seat': seat});

  @override
  PlayerViewDto get view => _view;

  @override
  void addObserver(IGameObserver observer) => _observers.add(observer);

  @override
  void removeObserver(IGameObserver observer) => _observers.remove(observer);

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
    final id = _nextId++;
    final answer = _pending[id] = Completer<CommandResultDto>();
    final socket = _socket;
    if (socket == null) {
      _pending.remove(id);
      return Future.value(
        const Rejected('Connection lost. Reconnecting — try again shortly.'),
      );
    }
    socket.send(jsonEncode(message(id)));
    return answer.future;
  }

  /// Stops reconnecting. The client is finished.
  void close() => _isClosed = true;

  void _attach(IGameSocket socket) {
    _socket = socket;
    socket.messages.listen(_receive, onDone: _dropped, onError: (Object _) {});
  }

  Future<void> _dropped() async {
    _socket = null;
    for (final answer in _pending.values) {
      answer.complete(const Rejected('Connection lost. Reconnecting…'));
    }
    _pending.clear();
    while (!_isClosed) {
      await Future<void>.delayed(_retryDelay);
      try {
        _attach(await _connector.connect());
        return;
      } on Object {
        // Not back yet; keep trying.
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
        for (final observer in List.of(_observers)) {
          observer.onChanged();
        }
      case 'seats':
        final seats = _codec.decodeSeats(json['seats']);
        if (seats == null) return;
        _seats = seats;
        _seatChanges.add(null);
      case 'result':
        final result = _codec.decodeResult(json['result']);
        _pending
            .remove(json['id'])
            ?.complete(
              result ?? const Rejected('The server sent an unreadable answer.'),
            );
      case 'error':
        _pending.remove(json['id'])?.complete(Rejected('${json['message']}'));
    }
  }
}
