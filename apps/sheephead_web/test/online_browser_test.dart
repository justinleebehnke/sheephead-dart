@TestOn('browser')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';
import 'package:sheephead_web/src/browser_seat_store.dart';
import 'package:sheephead_web/src/http_lobby.dart';

/// Runs in a real browser against a running server — so browser WebSockets
/// and CORS are exercised for real:
///
///   dart run ../../packages/sheephead_server/bin/server.dart --port 8090 &
///   flutter test --platform chrome test/online_browser_test.dart \
///       --dart-define=API=http://127.0.0.1:8090
const _api = String.fromEnvironment('API');

void main() {
  test('the browser opens a table, sits down and plays', () async {
    final lobby = HttpLobby(
      Uri.parse(_api),
      const ProtocolCodec(),
      const BrowserSeatStore(),
    );

    final code = await lobby.openTable(rounds: 1, aiSeats: 3);
    final client = await lobby.sitDown(code, 'Browser');

    expect(client.view.hand, hasLength(6));
    expect(client.view.isMyTurnToAct, isTrue);
    // The AIs may already have picked; make whatever move the view calls for.
    final advice = const AiFactory()
        .createAdvisor(GameConfig.spitzer4())
        .advise(client.view)!;
    expect(await client.submit(advice.command), isA<Accepted>());
    client.close();
  }, skip: _api.isEmpty ? 'needs --dart-define=API=…' : null);
}
