import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';

/// One seat at a game, wherever the game runs: this player's view, a signal
/// whenever it changes, and a way to act.
abstract interface class IGameClient {
  PlayerViewDto get view;

  /// One event per snapshot, in order.
  Stream<PlayerViewDto> get views;

  Future<CommandResultDto> submit(CommandDto command);

  /// A note about the connection for the screen, or null when all is well.
  Stream<String?> get status;

  /// Who sits where at an online table, each time it changes. Never fires
  /// for a game in this browser.
  Stream<List<TableSeatDto>> get seats;

  /// The names of everyone observing an online table, each time it
  /// changes. Never fires for a game in this browser.
  Stream<List<String>> get observers;

  /// Asks for a computer player in [seat]: an empty seat, or one whose
  /// player is disconnected.
  Future<CommandResultDto> seatAi(int seat);

  /// The decision being timed at an online table with a turn timer, each
  /// time it changes; null when none is. Never fires for an offline game.
  Stream<TurnClockDto?> get turnClock;

  /// Asks for more time on this player's current decision.
  Future<CommandResultDto> askMoreTime();

  /// The computer plays this seat while the player is away ([on]), or
  /// stops when they are back.
  Future<CommandResultDto> setAutopilot({required bool on});

  void close();
}
