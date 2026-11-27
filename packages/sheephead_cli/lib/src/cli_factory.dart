import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';

import 'ansi_screen_frame.dart';
import 'bury_selection.dart';
import 'cli_factory.interface.dart';
import 'cli_options.dto.dart';
import 'cli_table.dart';
import 'game_phase_factory.dart';
import 'http_server_lobby.dart';
import 'local_game_client.dart';
import 'plain_screen_frame.dart';
import 'screen_frame.interface.dart';
import 'sheephead_presenter.dart';
import 'terminal_presenter.interface.dart';

/// Builds the CLI's object graph: one human in seat 0 against three AIs.
class CliFactory implements ICliFactory {
  const CliFactory(this._engines, this._ais);

  final IEngineFactory _engines;
  final IAiFactory _ais;

  @override
  CliTable createTable(CliOptionsDto options) {
    const human = PlayerId(0);
    final config = GameConfig.spitzer4(roundsPerGame: options.rounds);
    final statedDeal = options.statedDeal;
    final seeded = _engines.createShuffler(options.seed);
    final session = _engines.createSession(
      config,
      statedDeal == null ? seeded : StatedDealShuffler(statedDeal, seeded),
    );

    final opponents = [
      for (var seat = 1; seat < config.playerCount; seat++)
        _ais.createPlayer(
          session,
          PlayerId(seat),
          _ais.createAi(options.opponents, config, seed: options.seed + seat),
        ),
    ];
    opponents.forEach(session.addObserver);

    return CliTable(
      presenter: SheepheadPresenter(
        LocalGameClient(session, human),
        _frame(options),
        GamePhaseFactory(BurySelection()),
        _ais.createAdvisor(config),
      ),
      opponents: opponents,
    );
  }

  @override
  Future<ITerminalPresenter> createRemote(CliOptionsDto options) async {
    final lobby = HttpServerLobby(
      options.server!,
      const ProtocolCodec(),
      aiKind: options.opponents.name,
    );
    final code =
        options.joinCode ??
        await lobby.openTable(
          rounds: options.rounds,
          aiSeats: [for (var i = 0; i < options.aiSeats; i++) 3 - i],
        );
    final ticket = await lobby.join(code, options.name);
    final client = await lobby.connect(code, ticket.token);
    return SheepheadPresenter(
      client,
      _frame(options, note: 'Table $code'),
      GamePhaseFactory(BurySelection()),
      _ais.createAdvisor(GameConfig.spitzer4(roundsPerGame: options.rounds)),
    );
  }

  IScreenFrame _frame(CliOptionsDto options, {String? note}) => options.isPlain
      ? PlainScreenFrame(note: note)
      : AnsiScreenFrame(note: note);
}
