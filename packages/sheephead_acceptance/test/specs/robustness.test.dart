import 'dart:io';

import 'package:sheephead_acceptance/sheephead_acceptance.dart';
import 'package:test/test.dart';

import '../support/harness.dart';

void main() {
  final game = useServer();

  test('an unknown table is not found', () async {
    final response = await game().driver.post('/tables/ZZZZ/seats', {
      'name': 'Alice',
    });
    expect(response.status, 404);
    expect(response.body['error'], isA<String>());
  });

  test('a fifth player is turned away', () async {
    final table = await game().createTable();
    await table.seatFourPlayers();
    final response = await game().driver.post('/tables/${table.code}/seats', {
      'name': 'Eve',
    });
    expect(response.status, 409);
  });

  test('a player needs a name', () async {
    final table = await game().createTable();
    final response = await game().driver.post(
      '/tables/${table.code}/seats',
      {},
    );
    expect(response.status, 400);
  });

  test('a malformed request is refused cleanly', () async {
    final response = await game().driver.postRaw('/tables', '{not json');
    expect(response.status, 400);
  });

  test('an impossible deal is refused', () async {
    final response = await game().driver.post('/tables', {'deal': 'QC 7D'});
    expect(response.status, 400);
  });

  test('an unknown route is not found', () async {
    expect((await game().driver.get('/nowhere')).status, 404);
  });

  test('a socket with a bad token is refused', () async {
    final table = await game().createTable();
    await expectLater(
      game().driver.connect(table.code, 'not-a-token'),
      throwsA(anything),
    );
  });

  test(
    'malformed messages get an error and the socket keeps working',
    () async {
      final table = await game().createTable(deal: stackedDeal);
      final [_, bob, _, _] = await table.seatFourPlayers();

      bob.connection.sendRaw('{not json');
      bob.connection.sendRaw(
        '{"type":"command","id":9,"command":{"type":"x"}}',
      );
      final errors = await waitFor(bob.connection.changes, () {
        final errors = bob.connection.messages
            .where((m) => m['type'] == 'error')
            .toList();
        return errors.length >= 2 ? errors : null;
      }, describe: () => 'Bob never got both errors.');
      expect(errors, hasLength(2));
      expect(await bob.picks(), isA<Object>());
      expect(bob.latestView!.isIPicker, isTrue);
    },
  );

  test('tables do not affect each other', () async {
    final first = await game().createTable(deal: stackedDeal);
    final second = await game().createTable(deal: stackedDeal);
    final [_, bobOne, _, _] = await first.seatFourPlayers();
    final [_, bobTwo, _, _] = await second.seatFourPlayers();

    await bobOne.picks();

    expect(bobTwo.isToAct, isTrue);
    expect(bobTwo.latestView!.isIPicker, isFalse);
  });

  group('outside test mode', () {
    final production = useServer(testMode: false);

    test('a stacked deal is refused', () async {
      final response = await production().driver.post('/tables', {
        'deal': stackedDeal,
      });
      expect(response.status, HttpStatus.forbidden);
    });

    test('a seeded shuffle is refused', () async {
      final response = await production().driver.post('/tables', {'seed': 1});
      expect(response.status, HttpStatus.forbidden);
    });

    test('an ordinary table can still be opened and joined', () async {
      final table = await production().createTable();
      expect((await table.join('Alice')).seat, 0);
    });
  });
}
