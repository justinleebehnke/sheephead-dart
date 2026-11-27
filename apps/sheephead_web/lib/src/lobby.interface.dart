import 'package:sheephead_engine/sheephead_engine.dart';

import 'game_client.interface.dart';

/// Reaching the server: opening tables and taking seats.
abstract interface class ILobby {
  /// Opens a table with AIs in the last [aiSeats] seats; returns its code.
  Future<String> openTable({
    required int rounds,
    required int aiSeats,
    GameEndRule gameEnd = GameEndRule.endOnSchedule,
    AllPassRule allPass = AllPassRule.doubles,
    bool isLeasterTricklessWinAllowed = false,
    bool isRoundOfDoublesCutEnabled = true,
    bool isTiedHandRoundOfDoubles = true,
  });

  /// Takes a seat at [code] (or takes back a remembered one) and connects.
  Future<IGameClient> sitDown(String code, String name);
}

class LobbyException implements Exception {
  const LobbyException(this.message);
  final String message;

  @override
  String toString() => message;
}
