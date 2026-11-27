import 'package:sheephead_engine/sheephead_engine.dart';

import 'ansi_screen_frame.dart';
import 'bury_selection.dart';
import 'cli_factory.interface.dart';
import 'cli_options.dto.dart';
import 'cli_table.dart';
import 'game_phase_factory.dart';
import 'plain_screen_frame.dart';
import 'sheephead_presenter.dart';
import 'stated_deal_shuffler.dart';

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
        session,
        human,
        options.isPlain ? PlainScreenFrame() : AnsiScreenFrame(),
        GamePhaseFactory(BurySelection()),
        _ais.createAdvisor(config),
      ),
      opponents: opponents,
    );
  }
}
