import 'dart:async';

import 'package:sheephead_acceptance/sheephead_acceptance.dart';
import 'package:sheephead_cli/sheephead_cli.dart';
import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

import '../support/harness.dart';

/// The real terminal client, wired by its real composition root, playing at
/// a table on the server. Only the keyboard and screen are stand-ins.
class Terminal {
  Terminal(
    Game game, {
    String? join,
    int ai = 0,
    required String name,
    ISeatStore? seats,
  }) {
    runSheephead(
      CliOptionsDto(
        seed: 1,
        isPlain: true,
        opponents: AiKind.passive,
        server: game.driver.baseUri,
        joinCode: join,
        name: name,
        aiSeats: ai,
      ),
      input: _keys.stream,
      seats: seats ?? MemorySeats(),
      output: (text) {
        _screen.write(text);
        _changes.add(null);
      },
    );
  }

  final _keys = StreamController<String>();
  final _screen = StringBuffer();
  final _changes = StreamController<void>.broadcast();

  String get screen => _screen.toString();

  void types(String line) => _keys.add(line);

  /// Waits until the screen shows [text], counting only output that arrived
  /// after [since] characters.
  Future<void> shows(String text, {int since = 0}) => waitFor(
    _changes.stream,
    () => screen.indexOf(text, since) >= 0 ? true : null,
    describe: () => 'The terminal never showed "$text". It shows:\n$screen',
  );

  /// The screens printed so far (plain mode ends each with a separator).
  List<String> get screens => screen.split('=====\n')..removeLast();

  /// Types [line] and waits for the screen it causes.
  Future<String> answers(String line) async {
    final before = screens.length;
    types(line);
    return waitFor(
      _changes.stream,
      () => screens.length > before ? screens.last : null,
      describe: () => 'Nothing followed "$line". Last screen:\n${screens.last}',
    );
  }

  /// Plays out the hand like a patient player: on a card prompt, tries each
  /// card until one is accepted; on a result, presses Enter.
  Future<void> playsOutTheHand() async {
    var current = screens.last;
    while (!current.contains('Hand Result')) {
      if (current.contains('Play a card')) {
        for (var card = 1; card <= 6; card++) {
          current = await answers('$card');
          if (!current.contains('!')) break;
        }
      } else if (current.contains('Press Enter')) {
        current = await answers('');
      } else {
        // Someone else is to act: wait for the next screen.
        final before = screens.length;
        current = await waitFor(
          _changes.stream,
          () => screens.length > before ? screens.last : null,
          describe: () => 'The game stalled at:\n$current',
        );
      }
    }
  }

  /// The code of the table, from the screen's footer.
  String get tableCode =>
      RegExp(r'Table (\w{4})').firstMatch(screen)!.group(1)!;

  Future<void> close() => _keys.close();
}

void main() {
  final game = useServer();

  test(
    'a terminal player opens a table and plays a hand against AIs',
    () async {
      final alice = Terminal(game(), name: 'Alice', ai: 3);

      // Passive AIs pass round to Alice, who deals.
      await alice.shows('Would you like to pick?');
      expect(await alice.answers('y'), contains('Bury 2 cards'));
      // The deal is random, so which question follows depends on whether
      // she holds the J♦: chop, announce the J♦ bury, or neither.
      final afterBury = await alice.answers('1,2');
      if (afterBury.contains('Announce')) {
        await alice.answers('y');
      } else if (afterBury.contains('chop')) {
        await alice.answers('n');
      }
      await alice.playsOutTheHand();

      expect(alice.screen, contains('Table '));
      await alice.close();
    },
  );

  test('a terminal player and an API player sit at the same table', () async {
    final alice = Terminal(game(), name: 'Alice', ai: 2);
    await alice.shows('Would you like to pick?');

    final table = Table(alice.tableCode, game().driver, game().codec);
    final bob = await table.join('Bob');
    expect(bob.seat, 1);

    // Bob is first to pick. He passes; the AIs pass; Alice sees it.
    final shownBefore = alice.screen.length;
    await bob.passes();
    await alice.shows('Player 1 passed', since: shownBefore);
    await alice.close();
  });

  test('running the same --join again takes back the same seat', () async {
    final alice = Terminal(game(), name: 'Alice', ai: 2);
    await alice.shows('Would you like to pick?');
    final code = alice.tableCode;
    final seats = MemorySeats();

    final bob = Terminal(game(), name: 'Bob', join: code, seats: seats);
    await bob.shows('Table $code');
    await bob.close();
    final bobAgain = Terminal(game(), name: 'Bob', join: code, seats: seats);
    await bobAgain.shows('Table $code');

    final response = await game().driver.get('/tables/$code');
    final kinds = [
      for (final s in response.body['seats']! as List<Object?>)
        (s! as Map)['kind'],
    ];
    expect(kinds, ['human', 'human', 'ai', 'ai']);
    await alice.close();
  });

  test('joining a table that does not exist says so', () async {
    final output = StringBuffer();
    await expectLater(
      runSheephead(
        CliOptionsDto(
          seed: 1,
          server: game().driver.baseUri,
          joinCode: 'ZZZZ',
          name: 'Eve',
        ),
        input: const Stream.empty(),
        output: output.write,
        seats: MemorySeats(),
      ),
      throwsA(
        isA<LobbyException>().having(
          (e) => e.message,
          'message',
          contains('ZZZZ'),
        ),
      ),
    );
  });
}

class MemorySeats implements ISeatStore {
  final _tokens = <String, String>{};

  @override
  String? tokenFor(Uri server, String code) => _tokens['$server $code'];

  @override
  void remember(Uri server, String code, String token) =>
      _tokens['$server $code'] = token;
}
