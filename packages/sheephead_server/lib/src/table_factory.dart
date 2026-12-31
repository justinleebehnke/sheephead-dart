import 'dart:math';

import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';

import 'create_table_request.dto.dart';
import 'game_table.dart';
import 'game_table.interface.dart';
import 'seat.dto.dart';
import 'clock.interface.dart';
import 'dart_turn_timers.dart';
import 'no_turn_clock.dart';
import 'system_clock.dart';
import 'autopilot_turn_expiry.dart';
import 'stall_report.dart';
import 'turn_clock.dart';
import 'turn_timers.interface.dart';
import 'session_ai_seater.dart';
import 'session_autopilots.dart';
import 'table_factory.interface.dart';
import 'archiving_journal.dart';
import 'game_archive.interface.dart';
import 'move_recording_session.dart';
import 'no_game_archive.dart';
import 'table_journal.dart';
import 'table_store.interface.dart';
import 'token_source.interface.dart';

class TableFactory implements ITableFactory {
  const TableFactory(
    this._engines,
    this._ais,
    this._tokens,
    this._store,
    this._codec, {
    ITurnTimers timers = const DartTurnTimers(),
    IClock clock = const SystemClock(),
    IGameArchive archive = const NoGameArchive(),
  }) : _timers = timers,
       _clock = clock,
       _archive = archive;

  /// How many finished hands a table keeps to be reviewed. A player's screen
  /// may run a hand or two behind the game; more would only fill the memory.
  static const _handsKept = 3;

  /// Where finished (and abandoned) games are kept for study.
  final IGameArchive _archive;

  final IEngineFactory _engines;
  final IAiFactory _ais;
  final ITokenSource _tokens;
  final ITableStore _store;
  final IProtocolCodec _codec;
  final ITurnTimers _timers;
  final IClock _clock;

  @override
  IGameTable create(String code, CreateTableRequestDto request) {
    // The seed is fixed now and saved, so a restart deals the same cards.
    final seeded = CreateTableRequestDto(
      rounds: request.rounds,
      handsPerGame: request.handsPerGame,
      seed: request.seed ?? Random.secure().nextInt(1 << 32),
      deal: request.deal,
      aiSeats: request.aiSeats,
      gameEnd: request.gameEnd,
      allPass: request.allPass,
      isLeasterTricklessWinAllowed: request.isLeasterTricklessWinAllowed,
      isRoundOfDoublesCutEnabled: request.isRoundOfDoublesCutEnabled,
      isTiedHandRoundOfDoubles: request.isTiedHandRoundOfDoubles,
      isPartnerOddsShown: request.isPartnerOddsShown,
      isLastTrickAutoPlayed: request.isLastTrickAutoPlayed,
      isAutoLayDown: request.isAutoLayDown,
      isObservingAllowed: request.isObservingAllowed,
      isKeptUntilOver: request.isKeptUntilOver,
      isFaceUp: request.isFaceUp,
      turnSeconds: request.turnSeconds,
      seatCount: request.seatCount,
      isCountingAidAllowed: request.isCountingAidAllowed,
      isHumanOnly: request.isHumanOnly,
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
      handsPerGame: request.handsPerGame,
      gameEnd: request.gameEnd,
      allPass: request.allPass,
      isLeasterTricklessWinAllowed: request.isLeasterTricklessWinAllowed,
      isRoundOfDoublesCutEnabled: request.isRoundOfDoublesCutEnabled,
      isTiedHandRoundOfDoubles: request.isTiedHandRoundOfDoubles,
      isPartnerOddsShown: request.isPartnerOddsShown,
      isLastTrickAutoPlayed: request.isLastTrickAutoPlayed,
      isAutoLayDown: request.isAutoLayDown,
      isFaceUp: request.isFaceUp,
      seatCount: request.seatCount,
      isCountingAidAllowed: request.isCountingAidAllowed,
    );
    final seed = request.seed!;
    final shuffled = _engines.createShuffler(seed);
    final deal = request.deal;
    // Everyone plays through the recorder, so every move is noted for the
    // archive: people's, the computer players' and the autopilot's.
    final hands = RecordingSession(
      _engines.createSession(
        config,
        deal == null ? shuffled : StatedDealShuffler(deal, shuffled),
      ),
      keep: _handsKept,
    );
    final session = MoveRecordingSession(hands, _codec);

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
    final journal = ArchivingJournal(
      TableJournal(_store, _codec, record),
      _archive,
      session,
      session,
    );
    final autopilots = SessionAutopilots(_ais, session, journal, config, seed);
    final autopilotSeats = <int, bool>{};
    final seatedLater = <int, AiKind>{};

    // Replaying the people's commands, and any computer players seated
    // mid-game, lets the AIs — which are seeded — make the same answers they
    // made the first time.
    for (final entry in [...?(record['commands'] as List?)]) {
      final saved = entry as Map;
      final seat = saved['seat'] as int;
      // The autopilot's moves are journaled; it is switched back on only
      // once they are replayed, so it never makes them twice.
      if (saved['autopilot'] case final bool isOn) {
        autopilotSeats[seat] = isOn;
        continue;
      }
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
      for (var seat = 0; seat < config.seatCount; seat++)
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

    // Nobody moves for a player out of time at a table for people only:
    // they are reported as stalling instead.
    final stalls = request.isHumanOnly ? StallReport() : null;
    final table = GameTable(
      code,
      session,
      _tokens,
      journal,
      aiSeater,
      autopilots,
      request.turnSeconds > 0
          ? TurnClock(
              _timers,
              _clock,
              stalls ?? AutopilotTurnExpiry(autopilots),
              seconds: request.turnSeconds,
            )
          : const NoTurnClock(),
      seats,
      seatByToken: seatByToken,
      isObservingAllowed: request.isObservingAllowed,
      isKeptUntilOver: request.isKeptUntilOver,
      isHumanOnly: request.isHumanOnly,
      stalls: stalls,
      moves: session,
      hands: hands,
      reviewer: HandReviewerFactory(_ais).create(config),
    );
    for (final MapEntry(key: seat, value: isOn) in autopilotSeats.entries) {
      if (isOn) autopilots.resume(seat);
    }
    // The table times decisions from here on, starting with this one.
    session.addObserver(table);
    table.onChanged();
    // The game is archived when it ends (or, restored already over, now).
    session.addObserver(journal);
    journal.onChanged();
    return table;
  }

  Map<String, Object?> _encodeRequest(CreateTableRequestDto request) => {
    'rounds': request.rounds,
    'handsPerGame': request.handsPerGame,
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
    'partnerOdds': request.isPartnerOddsShown,
    'autoLastTrick': request.isLastTrickAutoPlayed,
    'autoLayDown': request.isAutoLayDown,
    'allowObservers': request.isObservingAllowed,
    'keptUntilOver': request.isKeptUntilOver,
    'faceUp': request.isFaceUp,
    'turnSeconds': request.turnSeconds,
    'seats': request.seatCount,
    'countingAids': request.isCountingAidAllowed,
    'humanOnly': request.isHumanOnly,
  };

  CreateTableRequestDto _decodeRequest(Map<Object?, Object?> json) {
    final deal = json['deal'] as List?;
    return CreateTableRequestDto(
      rounds: json['rounds']! as int,
      handsPerGame: json['handsPerGame'] as int?,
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
      isPartnerOddsShown: json['partnerOdds'] as bool? ?? false,
      // Off for tables saved before they existed: those games are replayed
      // from their commands, which were played without them.
      isLastTrickAutoPlayed: json['autoLastTrick'] as bool? ?? false,
      isAutoLayDown: json['autoLayDown'] as bool? ?? false,
      isObservingAllowed: json['allowObservers'] as bool? ?? false,
      isKeptUntilOver: json['keptUntilOver'] as bool? ?? false,
      isFaceUp: json['faceUp'] as bool? ?? false,
      turnSeconds: json['turnSeconds'] as int? ?? 0,
      seatCount: json['seats'] as int? ?? 4,
      isCountingAidAllowed: json['countingAids'] as bool? ?? true,
      isHumanOnly: json['humanOnly'] as bool? ?? false,
    );
  }
}
