import 'package:sheephead_engine/sheephead_engine.dart';

/// What the terminal needs from a game, wherever it runs: this player's view,
/// a signal whenever it changes, and a way to act. Over a network the answer
/// to a command arrives later, so [submit] is asynchronous.
abstract interface class IGameClient {
  PlayerViewDto get view;
  void addObserver(IGameObserver observer);
  void removeObserver(IGameObserver observer);
  Future<CommandResultDto> submit(CommandDto command);
}
