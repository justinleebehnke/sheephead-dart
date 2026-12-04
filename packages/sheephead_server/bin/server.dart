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
                    (GET /feedback?token=…); unset, nobody can read it
  RESEND_API_KEY    Mails sign-in links through Resend; unset, nobody can
                    sign in
  MAIL_FROM         The sender, e.g. "Sheephead <play@sheephead.club>"
  SIGN_IN_LINK      The web app's link with the code left open, e.g.
                    "https://play.sheephead.club/?signIn="''';

/// Resend, when its key is set; otherwise nobody can sign in.
ISignInMailer _mailer(Map<String, String> env) {
  final key = env['RESEND_API_KEY'];
  if (key == null || key.isEmpty) return const NoSignInMailer();
  return ResendMailer(
    IoHttpPoster(HttpClient()),
    apiKey: key,
    from: env['MAIL_FROM'] ?? 'Sheephead <play@sheephead.club>',
    linkBase: env['SIGN_IN_LINK'] ?? 'https://play.sheephead.club/?signIn=',
  );
}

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
    mailer: _mailer(Platform.environment),
    // Set when the binary is compiled: dart compile exe -DBUILD=<commit>.
    build: const String.fromEnvironment('BUILD', defaultValue: 'dev'),
  );
  stdout.writeln(
    'Listening on ${server.baseUri} (Sheephead API $sheepheadVersion)',
  );
}
