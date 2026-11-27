import 'dart:io';
import 'dart:math';

import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;

import 'api.dart';
import 'create_table_parser.dart';
import 'random_token_source.dart';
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
}) async {
  const codec = ProtocolCodec();
  final tokens = RandomTokenSource(Random.secure());
  final api = Api(
    TableRegistry(
      TableFactory(const EngineFactory(), const AiFactory(), tokens),
      tokens,
    ),
    const CreateTableParser(codec),
    codec,
    testMode: testMode,
  );
  return _RunningServer(await shelf_io.serve(api.handle, host, port));
}
