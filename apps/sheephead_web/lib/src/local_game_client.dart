import 'dart:async';

import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';

import 'game_client.interface.dart';

/// A game running in the browser, against AI opponents. Works offline.
class LocalGameClient implements IGameClient, IGameObserver {
  LocalGameClient(this._session, this._seat) {
    _session.addObserver(this);
  }

  final IGameSession _session;
  final PlayerId _seat;
  final _views = StreamController<PlayerViewDto>.broadcast(sync: true);

  @override
  PlayerViewDto get view => _session.viewFor(_seat);

  @override
  Stream<PlayerViewDto> get views => _views.stream;

  @override
  Stream<String?> get status => const Stream.empty();

  @override
  Stream<List<TableSeatDto>> get seats => const Stream.empty();

  @override
  Future<CommandResultDto> seatAi(int seat) async =>
      const Rejected('Computer players are already in every other seat.');

  @override
  void onChanged() => _views.add(view);

  @override
  Future<CommandResultDto> submit(CommandDto command) async =>
      _session.submit(command);

  @override
  void close() {
    _session.removeObserver(this);
    _views.close();
  }
}
