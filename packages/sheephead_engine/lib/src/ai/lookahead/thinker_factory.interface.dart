import '../../game_config.dart';
import 'thinker.interface.dart';

abstract interface class IThinkerFactory {
  /// [seed] decides which deals are imagined.
  IThinker create(GameConfig config, {required int seed});
}
