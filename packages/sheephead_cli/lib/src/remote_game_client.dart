import 'dart:async';
import 'dart:convert';

import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';

import 'game_client.interface.dart';

/// A seat at a table on a server. Each view the server pushes is one
/// snapshot, announced to observers in the order it arrived.
class RemoteGameClient implements IGameClient {
  RemoteGameClient(
    this._incoming,
    this._send,
    this._codec, {
    required PlayerViewDto firstView,
  }) : _view = firstView {
    _incoming.listen(_receive);
  }

  final Stream<Object?> _incoming;
  final void Function(String message) _send;
  final IProtocolCodec _codec;
  final List<IGameObserver> _observers = [];
  final Map<int, Completer<CommandResultDto>> _pending = {};
  PlayerViewDto _view;
  int _nextId = 1;

  @override
  PlayerViewDto get view => _view;

  @override
  void addObserver(IGameObserver observer) => _observers.add(observer);

  @override
  void removeObserver(IGameObserver observer) => _observers.remove(observer);

  @override
  Future<CommandResultDto> submit(CommandDto command) {
    final id = _nextId++;
    final answer = _pending[id] = Completer<CommandResultDto>();
    _send(
      jsonEncode({
        'type': 'command',
        'id': id,
        'command': _codec.encodeCommand(command),
      }),
    );
    return answer.future;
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
