import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';

/// What the terminal needs from a game, wherever it runs: this player's view,
/// a signal whenever it changes, and a way to act. Over a network the answer
/// to a command arrives later, so [submit] is asynchronous.
abstract interface class IGameClient {
  PlayerViewDto get view;
  void addObserver(IGameObserver observer);
  void removeObserver(IGameObserver observer);
  Future<CommandResultDto> submit(CommandDto command);

  /// Who sits where at an online table; empty for a game in this process.
  List<TableSeatDto> get seats;

  /// Fires when [seats] changes.
  Stream<void> get seatChanges;

  /// Asks for a computer player in [seat] (an empty seat, or one whose
  /// player is disconnected).
  Future<CommandResultDto> seatAi(int seat);
}
