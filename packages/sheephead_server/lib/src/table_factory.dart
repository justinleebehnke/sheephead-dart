import 'dart:math';

import 'package:sheephead_engine/sheephead_engine.dart';

import 'create_table_request.dto.dart';
import 'game_table.dart';
import 'game_table.interface.dart';
import 'seat.dto.dart';
import 'table_factory.interface.dart';
import 'token_source.interface.dart';

class TableFactory implements ITableFactory {
  const TableFactory(this._engines, this._ais, this._tokens);

  final IEngineFactory _engines;
  final IAiFactory _ais;
  final ITokenSource _tokens;

  @override
  IGameTable create(String code, CreateTableRequestDto request) {
    final config = GameConfig.spitzer4(roundsPerGame: request.rounds);
    final seed = request.seed ?? Random.secure().nextInt(1 << 32);
    final shuffled = _engines.createShuffler(seed);
    final deal = request.deal;
    final session = _engines.createSession(
      config,
      deal == null ? shuffled : StatedDealShuffler(deal, shuffled),
    );

    final players = [
      for (final MapEntry(key: seat, value: kind) in request.aiSeats.entries)
        _ais.createPlayer(
          session,
          PlayerId(seat),
          _ais.createAi(kind, config, seed: seed + seat),
        ),
    ];
    players.forEach(session.addObserver);
    // The first to pick may be an AI: let every AI look at the deal.
    for (final player in players) {
      player.onChanged();
    }

    return GameTable(code, session, _tokens, [
      for (var seat = 0; seat < config.playerCount; seat++)
        switch (request.aiSeats[seat]) {
          final AiKind kind => SeatDto(kind: SeatKind.ai, name: kind.name),
          null => const SeatDto(kind: SeatKind.open, name: ''),
        },
    ]);
  }
}
