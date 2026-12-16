import '../game_config.dart';
import '../game_observer.interface.dart';
import '../game_session.interface.dart';
import '../player_id.dart';
import 'advisor.interface.dart';
import 'principles/equal_cards.interface.dart';
import 'ai_kind.dart';
import 'sheephead_ai.interface.dart';

abstract interface class IAiFactory {
  /// [seed] only matters to kinds that use randomness.
  ISheepheadAi createAi(AiKind kind, GameConfig config, {required int seed});

  /// An observer that plays [id]'s seat in [session] with [ai]. It must
  /// still be added to the session as an observer.
  IGameObserver createPlayer(
    IGameSession session,
    PlayerId id,
    ISheepheadAi ai,
  );

  /// The rules-based adviser behind [AiKind.rules], for coaching a human.
  IAdvisor createAdvisor(GameConfig config);

  /// Which cards do exactly what a given card does, so a play equal to
  /// the AI's counts as the AI's.
  IEqualCards createEqualCards(GameConfig config);
}
