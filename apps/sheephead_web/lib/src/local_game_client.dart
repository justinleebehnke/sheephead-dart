import 'dart:async';

import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';

import 'game_client.interface.dart';

/// A game running in the browser, against AI opponents. Works offline.
class LocalGameClient implements IGameClient, IGameObserver {
  LocalGameClient(this._session, this._seat, this._standIn) {
    _session.addObserver(this);
  }

  final IGameSession _session;
  final PlayerId _seat;

  /// A computer player for this seat, which plays only while the player is
  /// away.
  final IGameObserver _standIn;
  bool _isAway = false;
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
  Stream<List<String>> get observers => const Stream.empty();

  @override
  Stream<TurnClockDto?> get turnClock => const Stream.empty();

  @override
  Future<CommandResultDto> askMoreTime() async =>
      const Rejected('There is no turn timer against the computer.');

  @override
  Future<CommandResultDto> seatAi(int seat) async =>
      const Rejected('Computer players are already in every other seat.');

  @override
  Future<CommandResultDto> setAutopilot({required bool on}) async {
    if (on == _isAway) return const Accepted();
    _isAway = on;
    if (on) {
      _session.addObserver(_standIn);
      _standIn.onChanged();
    } else {
      _session.removeObserver(_standIn);
    }
    return const Accepted();
  }

  @override
  void onChanged() => _views.add(view);

  @override
  Future<CommandResultDto> submit(CommandDto command) async =>
      _session.submit(command);

  @override
  void close() {
    _session.removeObserver(this);
    _session.removeObserver(_standIn);
    _views.close();
  }
}
