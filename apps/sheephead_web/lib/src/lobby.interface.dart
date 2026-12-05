import 'package:sheephead_engine/sheephead_engine.dart';

import 'game_client.interface.dart';
import 'table_invite.dto.dart';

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
    bool isPartnerOddsShown = false,
    bool isLastTrickAutoPlayed = true,
    bool isAutoLayDown = true,
    bool isObservingAllowed = false,
    bool isFaceUp = false,
    int turnSeconds = 0,
    int seatCount = 4,
    AiKind opponents = AiKind.rules,
    bool isCountingAidAllowed = true,
  });

  /// Who is at [code], for an invite; a [LobbyException] if it is gone.
  Future<TableInviteDto> invite(String code);

  /// Joins [code] as an observer, if the table allows it, and connects.
  Future<IGameClient> watch(String code, String name);

  /// Takes a seat at [code] (or takes back a remembered one) and connects.
  Future<IGameClient> sitDown(String code, String name);
}

class LobbyException implements Exception {
  const LobbyException(this.message);
  final String message;

  @override
  String toString() => message;
}
