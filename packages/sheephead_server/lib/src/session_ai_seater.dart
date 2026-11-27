import 'package:sheephead_engine/sheephead_engine.dart';

import 'ai_seater.interface.dart';

/// Seats AIs at one session. Each AI is seeded from the table's seed and its
/// seat, so a table rebuilt after a restart gets the same answers.
class SessionAiSeater implements IAiSeater {
  const SessionAiSeater(this._ais, this._session, this._config, this._seed);

  final IAiFactory _ais;
  final IGameSession _session;
  final GameConfig _config;
  final int _seed;

  @override
  void seat(int seat, AiKind kind) {
    final player = _ais.createPlayer(
      _session,
      PlayerId(seat),
      _ais.createAi(kind, _config, seed: _seed + seat),
    );
    _session.addObserver(player);
    player.onChanged();
  }
}
