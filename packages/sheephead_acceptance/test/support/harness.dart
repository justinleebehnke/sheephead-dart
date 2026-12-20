import 'package:sheephead_acceptance/sheephead_acceptance.dart';
import 'package:sheephead_server/sheephead_server.dart';
import 'package:test/test.dart';

/// Starts a real server for each test — in this process, but listening on a
/// real port (chosen by the OS) — and hands the spec a [Game] that reaches it
/// over HTTP and WebSockets only.
Game Function() useServer({
  bool testMode = true,
  String? adminToken,
  ISignInMailer? mailer,
  IClock? clock,
  Duration rankedGrace = const Duration(minutes: 2),
  int humanTurnSeconds = 90,
}) {
  late IRunningServer server;
  late Game game;
  setUp(() async {
    server = await startServer(
      port: 0,
      testMode: testMode,
      adminToken: adminToken,
      mailer: mailer ?? const NoSignInMailer(),
      clock: clock ?? const SystemClock(),
      rankedGrace: rankedGrace,
      humanTurnSeconds: humanTurnSeconds,
    );
    game = Game(server.baseUri);
  });
  tearDown(() async {
    game.close();
    await server.close();
  });
  return () => game;
}

/// The server's clock, set by the spec: the edge hook for which day it is.
class TestClock implements IClock {
  TestClock(this.time);

  /// What the server reads as now.
  DateTime time;

  @override
  DateTime now() => time;
}

/// Alice (seat 0) deals. Bob, first to pick, holds the top trump; Carol
/// holds the J♦; the blind is 9♦ 8♦.
const stackedDeal =
    '9C KC 9S KS 9H KH '
    'QC 7D QS QH AC AS '
    'JD QD JC 10C 10S 10H '
    'JS JH AD 10D KD AH '
    '9D 8D';

/// Stands in for the mail service: keeps each sign-in link it is asked to
/// send, so a spec can follow it as the player would.
class Mailbox implements ISignInMailer {
  final _codes = <String, List<String>>{};

  @override
  Future<bool> sendSignInLink(String email, String code) async {
    (_codes[email] ??= []).add(code);
    return true;
  }

  /// The code in the last link mailed to [email], or null if none was.
  String? lastLinkFor(String email) => _codes[email]?.last;
}
