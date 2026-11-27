import 'package:sheephead_engine/sheephead_engine.dart';

import 'game_client.interface.dart';

class SeatTicketDto {
  const SeatTicketDto({required this.seat, required this.token});
  final int seat;
  final String token;
}

/// Reaching a Sheephead server: opening tables, taking seats, connecting.
/// Failures surface as [LobbyException] with a message fit for the player.
abstract interface class IServerLobby {
  Future<String> openTable({
    required int rounds,
    required List<int> aiSeats,
    GameEndRule gameEnd = GameEndRule.endOnSchedule,
    AllPassRule allPass = AllPassRule.doubles,
    bool isLeasterTricklessWinAllowed = false,
    bool isRoundOfDoublesCutEnabled = true,
    bool isTiedHandRoundOfDoubles = true,
  });
  Future<SeatTicketDto> join(String code, String name);
  Future<IGameClient> connect(String code, String token);
}

class LobbyException implements Exception {
  const LobbyException(this.message);
  final String message;

  @override
  String toString() => message;
}
