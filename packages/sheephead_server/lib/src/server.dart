import 'dart:io';
import 'dart:math';

import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;

import 'api.dart';
import 'create_table_parser.dart';
import 'file_table_store.dart';
import 'no_table_store.dart';
import 'random_token_source.dart';
import 'system_clock.dart';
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
Future<IRunningServer> startServer({
  int port = 0,
  bool testMode = false,
  String host = '127.0.0.1',
  String? dataDir,
  String build = 'dev',
}) async {
  const codec = ProtocolCodec();
  final tokens = RandomTokenSource(Random.secure());
  final store = dataDir == null
      ? const NoTableStore()
      : FileTableStore(dataDir);
  final tables = TableFactory(
    const EngineFactory(),
    const AiFactory(),
    tokens,
    store,
    codec,
  );
  final registry = TableRegistry(
    tables,
    tokens,
    const SystemClock(),
    idleLimit: const Duration(hours: 6),
    maxTables: 1000,
  );
  for (final record in store.loadAll()) {
    final table = tables.restore(record);
    if (table != null) registry.adopt(table);
  }
  final api = Api(
    registry,
    const CreateTableParser(codec),
    codec,
    testMode: testMode,
    build: build,
  );
  return _RunningServer(await shelf_io.serve(api.handle, host, port));
}
