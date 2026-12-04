import 'dart:math';

import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';

import 'clipboard.interface.dart';
import 'daily_match.dto.dart';
import 'daily_match.interface.dart';
import 'http_daily_match.dart';
import 'http_feedback_sender.dart';
import 'http_lobby.dart';
import 'http_scenario_review.dart';
import 'http_server_info.dart';
import 'local_game_client.dart';
import 'lobby.interface.dart';
import 'review_game_client.dart';
import 'scenario_review.dto.dart';
import 'scenario_review.interface.dart';
import 'seat_store.interface.dart';
import 'server_info.interface.dart';
import 'settings_store.interface.dart';
import 'share_text.dart';
import 'share_text.interface.dart';
import 'system_clipboard.dart';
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

  /// A finished daily hand again, offline and with helps on: the same deal
  /// from the same seat, and the AI in the other seats seeded as the
  /// server seeds it (seed + seat), so it plays as it did.
  TableController practice({required int seed, required int seat}) {
    // The daily rules; the server only switches its helps off.
    final config = GameConfig.daily();
    const engines = EngineFactory();
    const ais = AiFactory();
    final session = engines.createSession(config, engines.createShuffler(seed));
    final me = PlayerId(seat);
    final opponents = [
      for (var i = 0; i < config.seatCount; i++)
        if (i != seat)
          ais.createPlayer(
            session,
            PlayerId(i),
            ais.createAi(AiKind.rules, config, seed: seed + i),
          ),
    ];
    opponents.forEach(session.addObserver);
    final controller = TableController(
      LocalGameClient(
        session,
        me,
        ais.createPlayer(
          session,
          me,
          ais.createAi(AiKind.rules, config, seed: seed + seat),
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

  /// One of the AI's decisions to review, offline: the scenario's deal
  /// from its seat, the AI seeded as when the scenario was found
  /// (seed + seat) making the seat's choices until the decision, which is
  /// the reviewer's. [decided] is their choice there.
  ({TableController controller, Future<CommandDto> decided}) review(
    ScenarioTicketDto ticket,
  ) {
    final config = GameConfig.daily();
    const engines = EngineFactory();
    const ais = AiFactory();
    final seed = ticket.seed;
    final session = engines.createSession(config, engines.createShuffler(seed));
    final others = [
      for (var i = 0; i < config.seatCount; i++)
        if (i != ticket.seat)
          ais.createPlayer(
            session,
            PlayerId(i),
            ais.createAi(AiKind.rules, config, seed: seed + i),
          ),
    ];
    others.forEach(session.addObserver);
    final client = ReviewGameClient(
      session,
      PlayerId(ticket.seat),
      ais.createAi(AiKind.rules, config, seed: seed + ticket.seat),
      ticket.decision,
    );
    final controller = TableController(
      client,
      ais.createAdvisor(config),
      pace: _pace,
      feedback: HttpFeedbackSender(server),
      isReview: true,
    );
    for (final other in others) {
      other.onChanged();
    }
    client.onChanged();
    return (controller: controller, decided: client.decided);
  }

  IScenarioReview scenarioReview() => HttpScenarioReview(server);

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

  IDailyMatch dailyMatch() => HttpDailyMatch(server);

  IShareText shareText() => const ShareText();

  IClipboard clipboard() => const SystemClipboard();

  /// Sits down at a daily-match hand: the server has already seated the
  /// player, so its token is remembered and the seat taken back. No helps.
  Future<TableController> daily(DailyTicketDto ticket) async {
    _seats.remember(ticket.code, ticket.token);
    final client = await lobby().sitDown(ticket.code, 'You');
    return TableController(
      client,
      const AiFactory().createAdvisor(GameConfig.daily()),
      tableCode: ticket.code,
      pace: _pace,
      feedback: HttpFeedbackSender(server),
      areHelpsAllowed: false,
    );
  }
}
