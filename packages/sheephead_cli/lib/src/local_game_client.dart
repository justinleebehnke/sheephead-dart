import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';

import 'game_client.interface.dart';

/// A game running in this process: the engine answers at once.
class LocalGameClient implements IGameClient {
  const LocalGameClient(this._session, this._player);

  final IGameSession _session;
  final PlayerId _player;

  @override
  PlayerViewDto get view => _session.viewFor(_player);

  @override
  void addObserver(IGameObserver observer) => _session.addObserver(observer);

  @override
  void removeObserver(IGameObserver observer) =>
      _session.removeObserver(observer);

  @override
  Future<CommandResultDto> submit(CommandDto command) async =>
      _session.submit(command);

  @override
  List<TableSeatDto> get seats => const [];

  @override
  Stream<void> get seatChanges => const Stream.empty();

  @override
  Future<CommandResultDto> seatAi(int seat) async =>
      const Rejected('Computer players are already in every other seat.');
}
