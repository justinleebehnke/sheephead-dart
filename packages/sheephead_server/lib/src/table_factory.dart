import 'dart:math';

import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';

import 'create_table_request.dto.dart';
import 'game_table.dart';
import 'game_table.interface.dart';
import 'seat.dto.dart';
import 'session_ai_seater.dart';
import 'table_factory.interface.dart';
import 'table_journal.dart';
import 'table_store.interface.dart';
import 'token_source.interface.dart';

class TableFactory implements ITableFactory {
  const TableFactory(
    this._engines,
    this._ais,
    this._tokens,
    this._store,
    this._codec,
  );

  final IEngineFactory _engines;
  final IAiFactory _ais;
  final ITokenSource _tokens;
  final ITableStore _store;
  final IProtocolCodec _codec;

  @override
  IGameTable create(String code, CreateTableRequestDto request) {
    // The seed is fixed now and saved, so a restart deals the same cards.
    final seeded = CreateTableRequestDto(
      rounds: request.rounds,
      seed: request.seed ?? Random.secure().nextInt(1 << 32),
      deal: request.deal,
      aiSeats: request.aiSeats,
      gameEnd: request.gameEnd,
      allPass: request.allPass,
      isLeasterTricklessWinAllowed: request.isLeasterTricklessWinAllowed,
      isRoundOfDoublesCutEnabled: request.isRoundOfDoublesCutEnabled,
      isTiedHandRoundOfDoubles: request.isTiedHandRoundOfDoubles,
    );
    final record = {'code': code, 'request': _encodeRequest(seeded)};
    _store.save(code, record);
    return _build(code, seeded, record);
  }

  @override
  IGameTable? restore(Map<String, Object?> record) {
    try {
      final code = record['code']! as String;
      final request = _decodeRequest(record['request']! as Map);
      return _build(code, request, record);
    } on Object {
      // A record from an older or damaged file: leave it out.
      return null;
    }
  }

  IGameTable _build(
    String code,
    CreateTableRequestDto request,
    Map<String, Object?> record,
  ) {
    final config = GameConfig.spitzer4(
      roundsPerGame: request.rounds,
      gameEnd: request.gameEnd,
      allPass: request.allPass,
      isLeasterTricklessWinAllowed: request.isLeasterTricklessWinAllowed,
      isRoundOfDoublesCutEnabled: request.isRoundOfDoublesCutEnabled,
      isTiedHandRoundOfDoubles: request.isTiedHandRoundOfDoubles,
    );
    final seed = request.seed!;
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

    final aiSeater = SessionAiSeater(_ais, session, config, seed);
    final seatedLater = <int, AiKind>{};

    // Replaying the people's commands, and any computer players seated
    // mid-game, lets the AIs — which are seeded — make the same answers they
    // made the first time.
    for (final entry in [...?(record['commands'] as List?)]) {
      final saved = entry as Map;
      final seat = saved['seat'] as int;
      if (saved['ai'] case final String kindName) {
        final kind = AiKind.values.byName(kindName);
        seatedLater[seat] = kind;
        aiSeater.seat(seat, kind);
        continue;
      }
      final command = _codec.decodeCommand(saved['command'], PlayerId(seat));
      if (command != null) session.submit(command);
    }

    final seats = [
      for (var seat = 0; seat < config.playerCount; seat++)
        switch (request.aiSeats[seat]) {
          final AiKind kind => SeatDto(kind: SeatKind.ai, name: kind.name),
          null => const SeatDto(kind: SeatKind.open, name: ''),
        },
    ];
    final seatByToken = <String, int>{};
    for (final entry in [...?(record['seats'] as List?)]) {
      final saved = entry as Map;
      final seat = saved['seat'] as int;
      seats[seat] = SeatDto(
        kind: SeatKind.human,
        name: saved['name'] as String,
      );
      seatByToken[saved['token'] as String] = seat;
    }
    for (final MapEntry(key: seat, value: kind) in seatedLater.entries) {
      seats[seat] = SeatDto(kind: SeatKind.ai, name: kind.name);
      seatByToken.removeWhere((_, s) => s == seat);
    }

    return GameTable(
      code,
      session,
      _tokens,
      TableJournal(_store, _codec, record),
      aiSeater,
      seats,
      seatByToken: seatByToken,
    );
  }

  Map<String, Object?> _encodeRequest(CreateTableRequestDto request) => {
    'rounds': request.rounds,
    'seed': request.seed,
    'deal': request.deal?.map(_codec.encodeCard).toList(),
    'aiSeats': {
      for (final MapEntry(:key, :value) in request.aiSeats.entries)
        '$key': value.name,
    },
    'gameEnd': request.gameEnd.name,
    'allPass': request.allPass.name,
    'leasterTricklessWin': request.isLeasterTricklessWinAllowed,
    'cutDoubles': request.isRoundOfDoublesCutEnabled,
    'tiedHandDoubles': request.isTiedHandRoundOfDoubles,
  };

  CreateTableRequestDto _decodeRequest(Map<Object?, Object?> json) {
    final deal = json['deal'] as List?;
    return CreateTableRequestDto(
      rounds: json['rounds']! as int,
      seed: json['seed']! as int,
      deal: deal?.map((c) => _codec.decodeCard(c)!).toList(),
      aiSeats: {
        for (final MapEntry(:key, :value) in (json['aiSeats']! as Map).entries)
          int.parse(key as String): AiKind.values.byName(value as String),
      },
      gameEnd: GameEndRule.values.byName(json['gameEnd']! as String),
      // Records saved before these settings existed get the defaults.
      allPass: AllPassRule.values.byName(
        json['allPass'] as String? ?? AllPassRule.doubles.name,
      ),
      isLeasterTricklessWinAllowed:
          json['leasterTricklessWin'] as bool? ?? false,
      isRoundOfDoublesCutEnabled: json['cutDoubles'] as bool? ?? true,
      isTiedHandRoundOfDoubles: json['tiedHandDoubles'] as bool? ?? true,
    );
  }
}
