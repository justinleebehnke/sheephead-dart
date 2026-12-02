import 'dart:math';

import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';

import 'http_feedback_sender.dart';
import 'http_lobby.dart';
import 'http_server_info.dart';
import 'local_game_client.dart';
import 'lobby.interface.dart';
import 'seat_store.interface.dart';
import 'server_info.interface.dart';
import 'settings_store.interface.dart';
import 'table_controller.dart';

/// Builds games for the app: offline against the AI, or online.
class GameFactory {
  const GameFactory(this.server, this._seats, [this._pace]);

  final Uri server;
  final ISeatStore _seats;

  /// Where each player's own settings (pace, helps) are kept between tables,
  /// if anywhere.
  final ISettingsStore? _pace;

  TableController offline({
    required int rounds,
    GameEndRule gameEnd = GameEndRule.endOnSchedule,
    AllPassRule allPass = AllPassRule.doubles,
    bool isLeasterTricklessWinAllowed = false,
    bool isRoundOfDoublesCutEnabled = true,
    bool isTiedHandRoundOfDoubles = true,
    bool isPartnerOddsShown = false,
    bool isLastTrickAutoPlayed = true,
    bool isAutoLayDown = true,
    bool isFaceUp = false,
    int seatCount = 4,
    AiKind opponentKind = AiKind.rules,
    bool isCountingAidAllowed = true,
  }) {
    final config = GameConfig.spitzer4(
      roundsPerGame: rounds,
      gameEnd: gameEnd,
      allPass: allPass,
      isLeasterTricklessWinAllowed: isLeasterTricklessWinAllowed,
      isRoundOfDoublesCutEnabled: isRoundOfDoublesCutEnabled,
      isTiedHandRoundOfDoubles: isTiedHandRoundOfDoubles,
      isPartnerOddsShown: isPartnerOddsShown,
      isLastTrickAutoPlayed: isLastTrickAutoPlayed,
      isAutoLayDown: isAutoLayDown,
      isFaceUp: isFaceUp,
      seatCount: seatCount,
      isCountingAidAllowed: isCountingAidAllowed,
    );
    const engines = EngineFactory();
    const ais = AiFactory();
    final seed = Random().nextInt(1 << 31);
    final session = engines.createSession(config, engines.createShuffler(seed));
    final opponents = [
      for (var seat = 1; seat < seatCount; seat++)
        ais.createPlayer(
          session,
          PlayerId(seat),
          ais.createAi(opponentKind, config, seed: seed + seat),
        ),
    ];
    opponents.forEach(session.addObserver);
    final controller = TableController(
      LocalGameClient(
        session,
        const PlayerId(0),
        ais.createPlayer(
          session,
          const PlayerId(0),
          ais.createAi(AiKind.rules, config, seed: seed),
        ),
      ),
      ais.createAdvisor(config),
      pace: _pace,
      feedback: HttpFeedbackSender(server),
    );
    for (final opponent in opponents) {
      opponent.onChanged();
    }
    return controller;
  }

  IServerInfo serverInfo() => HttpServerInfo(server);

  ILobby lobby() => HttpLobby(server, const ProtocolCodec(), _seats);

  /// Watches [code] as an observer: every card face up, nothing to play.
  Future<TableController> watch(String code, String name) async {
    final client = await lobby().watch(code, name);
    return TableController(
      client,
      const AiFactory().createAdvisor(GameConfig.spitzer4()),
      tableCode: code.trim().toUpperCase(),
      isObserving: true,
      pace: _pace,
      feedback: HttpFeedbackSender(server),
    );
  }

  Future<TableController> online(String code, String name) async {
    final client = await lobby().sitDown(code, name);
    return TableController(
      client,
      const AiFactory().createAdvisor(GameConfig.spitzer4()),
      tableCode: code.trim().toUpperCase(),
      pace: _pace,
      feedback: HttpFeedbackSender(server),
    );
  }
}
