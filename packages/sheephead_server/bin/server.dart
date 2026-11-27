import 'dart:io';

import 'package:sheephead_server/sheephead_server.dart';

const _usage = '''
Usage: server [--port <n>] [--host <address>] [--test-mode]

  --port <n>        Port to listen on; 0 lets the OS choose (default 8080)
  --host <address>  Address to bind (default 127.0.0.1; 0.0.0.0 for all)
  --test-mode       Accept the seed and stacked-deal test hooks''';

Future<void> main(List<String> arguments) async {
  var port = 8080;
  var host = '127.0.0.1';
  var testMode = false;
  for (var i = 0; i < arguments.length; i++) {
    switch (arguments[i]) {
      case '--port' when i + 1 < arguments.length:
        port = int.tryParse(arguments[++i]) ?? -1;
      case '--host' when i + 1 < arguments.length:
        host = arguments[++i];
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
  final server = await startServer(port: port, host: host, testMode: testMode);
  stdout.writeln('Listening on ${server.baseUri}');
}
