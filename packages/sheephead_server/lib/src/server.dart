import 'dart:io';
import 'dart:math';

import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;

import 'api.dart';
import 'create_table_parser.dart';
import 'daily_desk.dart';
import 'feedback_desk.dart';
import 'game_archive_desk.dart';
import 'file_record_store.dart';
import 'file_table_store.dart';
import 'memory_record_store.dart';
import 'name_desk.dart';
import 'no_sign_in_mailer.dart';
import 'sign_in_desk.dart';
import 'sign_in_mailer.interface.dart';
import 'scenario_desk.dart';
import 'scenario_routes.dart';
import 'sign_in_routes.dart';
import 'training_desk.dart';
import 'training_routes.dart';
import 'daily_play_routes.dart';
import 'daily_tables.dart';
import 'coached_hand_review.dart';
import 'record_store.interface.dart';
import 'no_table_store.dart';
import 'random_token_source.dart';
import 'clock.interface.dart';
import 'random_seed_source.dart';
import 'elo_rater.dart';
import 'grace_away_watch.dart';
import 'hand_review_routes.dart';
import 'human_ranked_routes.dart';
import 'human_ranked_tables.dart';
import 'ranked_routes.dart';
import 'ranked_tables.dart';
import 'replay_ai_scorer.dart';
import 'system_clock.dart';
import 'tournament_tables.dart';
import 'tournament_routes.dart';
import 'seated_ai_scorer.dart';
import 'tournament_ai.dart';
import 'tournament_desk.dart';
import 'grace_leave_watch.dart';
import 'dart_turn_timers.dart';
import 'table_factory.dart';
import 'table_registry.dart';

abstract interface class IRunningServer {
  Uri get baseUri;
  Future<void> close();
}

class _RunningServer implements IRunningServer {
  _RunningServer(this._server);

  final HttpServer _server;

  @override
  Uri get baseUri =>
      Uri(scheme: 'http', host: _server.address.host, port: _server.port);

  @override
  Future<void> close() => _server.close(force: true);
}

/// Builds the server's object graph and starts listening. [port] 0 lets the
/// OS choose. [testMode] allows the seed and stacked-deal test hooks.
/// [clock] says what time it is: the system's, except in specs.
/// [rankedGrace] is how long a ranked player may be away before the
/// computer finishes their hand (or, mid-hand in a human ranked match,
/// before the match ends). [humanTurnSeconds] is how long each decision in
/// a human ranked match gets.
Future<IRunningServer> startServer({
  int port = 0,
  bool testMode = false,
  String host = '127.0.0.1',
  String? dataDir,
  String build = 'dev',
  String? adminToken,
  ISignInMailer mailer = const NoSignInMailer(),
  IClock clock = const SystemClock(),
  Duration rankedGrace = const Duration(minutes: 2),
  int humanTurnSeconds = 90,
}) async {
  const codec = ProtocolCodec();
  final tokens = RandomTokenSource(Random.secure());
  final store = dataDir == null
      ? const NoTableStore()
      : FileTableStore(dataDir);
  final archive = GameArchiveDesk(
    dataDir == null
        ? MemoryRecordStore()
        : FileRecordStore('$dataDir/games', timeKey: 'archivedAt'),
    tokens,
    clock,
    adminToken: adminToken,
  );
  final tables = TableFactory(
    const EngineFactory(),
    const AiFactory(),
    tokens,
    store,
    codec,
    archive: archive,
  );
  final registry = TableRegistry(
    tables,
    tokens,
    clock,
    idleLimit: const Duration(hours: 6),
    maxTables: 1000,
  );
  for (final record in store.loadAll()) {
    final table = tables.restore(record);
    if (table != null) registry.adopt(table);
  }
  final feedback = FeedbackDesk(
    dataDir == null
        ? MemoryRecordStore()
        : FileRecordStore('$dataDir/feedback'),
    tokens,
    clock,
    adminToken: adminToken,
  );
  IRecordStore records(String name, String timeKey) => dataDir == null
      ? MemoryRecordStore()
      : FileRecordStore('$dataDir/$name', timeKey: timeKey);
  final days = DailyDesk(
    records('daily', 'uploadedAt'),
    clock,
    const DailyDayCodec(),
    adminToken: adminToken,
  );
  final accounts = SignInDesk(records('sign_in', 'at'), tokens, clock, mailer);
  final names = NameDesk(records('names', 'at'), clock);
  final training = TrainingDesk(records('training', 'at'), clock);
  final scenarios = ScenarioDesk(
    records('scenarios', 'uploadedAt'),
    records('scenario_answers', 'at'),
    clock,
    const ScenarioCodec(codec),
    adminToken: adminToken,
  );
  final tournaments = TournamentDesk(
    records('tournaments', 'createdAt'),
    clock,
    RandomSeedSource(Random.secure()),
    adminToken: adminToken,
  );
  final api = Api(
    registry,
    const CreateTableParser(codec),
    codec,
    feedback,
    archive,
    days,
    [
      HandReviewRoutes(registry, const HandReviewCodec(codec)),
      SignInRoutes(accounts, names),
      TrainingRoutes(accounts, training),
      ScenarioRoutes(accounts, scenarios, codec),
      RankedRoutes(
        accounts,
        RankedTables(
          registry,
          records('ranked', 'code'),
          const ReplayAiScorer(
            EngineHandReplayer(EngineFactory(), AiFactory()),
          ),
          RandomSeedSource(Random.secure()),
          GraceLeaveWatch(const DartTurnTimers(), rankedGrace),
          clock,
        ),
        names,
      ),
      HumanRankedRoutes(
        accounts,
        HumanRankedTables(
          registry,
          records('human_ranked', 'code'),
          GraceAwayWatch(const DartTurnTimers(), rankedGrace),
          const EloRater(),
          turnSeconds: humanTurnSeconds,
        ),
        names,
      ),
      TournamentRoutes(
        accounts,
        tournaments,
        TournamentTables(
          registry,
          records('tournament_tables', 'code'),
          tournaments,
          clock,
          [
            TournamentAi(
              'Our AI',
              const ReplayAiScorer(
                EngineHandReplayer(EngineFactory(), AiFactory()),
              ),
              records('tournament_ai', 'id'),
            ),
            TournamentAi(
              'Our strongest AI',
              const SeatedAiScorer(
                EngineFactory(),
                AiFactory(),
                AiKind.strongest,
              ),
              records('tournament_strongest_ai', 'id'),
            ),
          ],
        ),
        names,
      ),
      DailyPlayRoutes(
        accounts,
        DailyTables(
          days,
          registry,
          records('daily_tables', 'date'),
          const CoachedHandReview(
            HindsightCoach(EngineHandReplayer(EngineFactory(), AiFactory())),
            codec,
          ),
        ),
        names,
      ),
    ],
    testMode: testMode,
    build: build,
  );
  return _RunningServer(await shelf_io.serve(api.handle, host, port));
}
