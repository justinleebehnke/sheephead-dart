import 'dart:io';

import 'package:sheephead_protocol/sheephead_protocol.dart';
import 'package:sheephead_server/sheephead_server.dart';

const _usage = '''
Usage: server [--port <n>] [--host <address>] [--data-dir <path>] [--test-mode]

  --port <n>        Port to listen on; 0 lets the OS choose (default 8080)
  --host <address>  Address to bind (default 127.0.0.1; 0.0.0.0 for all)
  --data-dir <path> Keep tables in this directory so they survive a restart
                    (default: memory only)
  --test-mode       Accept the seed and stacked-deal test hooks

Environment:
  ADMIN_TOKEN       The maintainer's secret for reading feedback
                    (GET /feedback?token=…); unset, nobody can read it''';

Future<void> main(List<String> arguments) async {
  var port = 8080;
  var host = '127.0.0.1';
  var testMode = false;
  String? dataDir;
  for (var i = 0; i < arguments.length; i++) {
    switch (arguments[i]) {
      case '--port' when i + 1 < arguments.length:
        port = int.tryParse(arguments[++i]) ?? -1;
      case '--host' when i + 1 < arguments.length:
        host = arguments[++i];
      case '--data-dir' when i + 1 < arguments.length:
        dataDir = arguments[++i];
      case '--test-mode':
        testMode = true;
      default:
        stderr.writeln(_usage);
        exitCode = 64;
        return;
    }
  }
  if (port < 0) {
    stderr.writeln(_usage);
    exitCode = 64;
    return;
  }
  final server = await startServer(
    port: port,
    host: host,
    testMode: testMode,
    dataDir: dataDir,
    adminToken: Platform.environment['ADMIN_TOKEN'],
    // Set when the binary is compiled: dart compile exe -DBUILD=<commit>.
    build: const String.fromEnvironment('BUILD', defaultValue: 'dev'),
  );
  stdout.writeln(
    'Listening on ${server.baseUri} (Sheephead API $sheepheadVersion)',
  );
}
