@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';
import 'package:sheephead_server/sheephead_server.dart';
import 'package:sheephead_web/src/http_lobby.dart';
import 'package:sheephead_web/src/lobby.interface.dart';
import 'package:sheephead_web/src/seat_store.interface.dart';

class _Seats implements ISeatStore {
  @override
  String? tokenFor(String code) => null;
  @override
  void remember(String code, String token) {}
}

void main() {
  late IRunningServer server;
  late HttpLobby lobby;

  setUp(() async {
    HttpOverrides.global = null;
    server = await startServer();
    lobby = HttpLobby(server.baseUri, const ProtocolCodec(), _Seats());
  });
  tearDown(() => server.close());

  test('an invite names who opened the table and the seats left', () async {
    // Given
    final code = await lobby.openTable(rounds: 1, aiSeats: 1);
    final client = await lobby.sitDown(code, 'Jake');

    // When
    final invite = await lobby.invite(code.toLowerCase());

    // Then
    expect(invite.code, code);
    expect(invite.host, 'Jake');
    expect(invite.openSeats, 2);
    client.close();
  });

  test('an invite to a table that is gone says so', () async {
    // When
    final invite = lobby.invite('NOPE');

    // Then
    await expectLater(invite, throwsA(isA<LobbyException>()));
  });
}
