import 'game_config.dart';
import 'game_session.interface.dart';
import 'shuffler.interface.dart';

abstract interface class IEngineFactory {
  /// Builds a session that has already dealt its first hand and rests at the
  /// first pick. Throws [ArgumentError] for a config that cannot be dealt.
  IGameSession createSession(GameConfig config, IShuffler shuffler);

  /// A shuffler whose order is fully determined by [seed].
  IShuffler createShuffler(int seed);
}
