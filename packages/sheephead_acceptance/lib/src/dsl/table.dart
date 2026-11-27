import 'dart:async';

import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';

import '../drivers/server_driver.dart';
import 'player.dart';
import 'waiting.dart';

/// One game table on the server, and the players the spec has seated.
class Table {
  Table(this.code, this._driver, this._codec);

  final String code;
  final ServerDriver _driver;
  final IProtocolCodec _codec;
  final List<Player> players = [];

  /// Takes the next free seat and connects to it.
  Future<Player> join(String name) async {
    final response = await _driver.post('/tables/$code/seats', {'name': name});
    if (response.status != 201) {
      throw StateError('$name could not join: ${response.body}');
    }
    final token = response.body['token']! as String;
    final connection = await _driver.connect(code, token);
    final player = Player(
      name,
      response.body['seat']! as int,
      connection,
      _codec,
      () => _driver.connect(code, token),
    );
    players.add(player);
    // Every player is shown the table as it stands the moment they connect.
    await player.sees((_) => true, what: 'any view');
    return player;
  }

  /// Seats Alice, Bob, Carol and Dave, in seats 0 to 3.
  Future<List<Player>> seatFourPlayers() async => [
    for (final name in ['Alice', 'Bob', 'Carol', 'Dave']) await join(name),
  ];

  /// Waits until one of the seated players is told to act in [phase], and
  /// returns them.
  Future<Player> playerToAct<P extends PhaseViewDto>() {
    return waitFor(
      _anyChange,
      () => players
          .where((p) => p.isToAct && p.latestView!.phase is P)
          .firstOrNull,
      describe: () =>
          'Nobody was told to act in $P. Last phases: '
          '${[for (final p in players) '${p.name}: ${p.phaseNames.lastOrNull}'].join('; ')}',
    );
  }

  /// Everyone ahead of [player] in the pick order passes.
  Future<void> passUntil(Player player) async {
    for (
      var next = await playerToAct<PickPhaseViewDto>();
      next != player;
      next = await playerToAct<PickPhaseViewDto>()
    ) {
      await next.passes();
    }
  }

  Future<void> everyonePasses() async {
    for (var i = 0; i < players.length; i++) {
      await (await playerToAct<PickPhaseViewDto>()).passes();
    }
  }

  /// Each player offered the steal declines it, until trick play starts.
  Future<void> everyoneDeclinesTheSteal() async {
    while (true) {
      // Either the next player offered the steal, or `true` once play starts.
      final next = await waitFor<Object>(
        _anyChange,
        () =>
            players
                .where(
                  (p) => p.isToAct && p.latestView!.phase is StealPhaseViewDto,
                )
                .firstOrNull ??
            (players.any(
                  (p) =>
                      p.isToAct && p.latestView!.phase is TrickPlayPhaseViewDto,
                )
                ? true
                : null),
        describe: () => 'The steal offer never finished.',
      );
      if (next is! Player) return;
      await next.declinesTheSteal();
    }
  }

  /// Every card of the hand is played, each player playing their first legal
  /// card, until someone is shown the hand's result.
  Future<void> playOutTheHand() async {
    for (var card = 0; card < 24; card++) {
      await (await playerToAct<TrickPlayPhaseViewDto>()).playsAnyLegalCard();
    }
  }

  Stream<void> get _anyChange =>
      StreamGroup.merge([for (final p in players) p.connection.changes]);
}

/// Minimal stream merging, to avoid a dependency for one function.
abstract final class StreamGroup {
  static Stream<void> merge(List<Stream<void>> streams) {
    final controller = StreamController<void>.broadcast();
    final subscriptions = [
      for (final stream in streams) stream.listen(controller.add),
    ];
    controller.onCancel = () {
      for (final s in subscriptions) {
        s.cancel();
      }
    };
    return controller.stream;
  }
}
