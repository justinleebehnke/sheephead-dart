import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';

import '../drivers/player_connection.dart';
import 'waiting.dart';

/// A seat the spec controls, spoken to in game terms.
class Player {
  Player(this.name, this.seat, this.connection, this._codec);

  final String name;
  final int seat;
  final PlayerConnection connection;
  final IProtocolCodec _codec;

  /// Every view this player has been shown, oldest first.
  List<PlayerViewDto> get views => [
    for (final message in connection.messages)
      if (message['type'] == 'view')
        _codec.decodeView(message['view'] as Map<String, Object?>)!,
  ];

  PlayerViewDto? get latestView => views.lastOrNull;

  bool get isToAct => latestView?.isMyTurnToAct ?? false;

  /// The names of the phases this player has been shown, in order.
  List<String> get phaseNames => [
    for (final view in views)
      view.phase.runtimeType.toString().replaceAll('PhaseViewDto', ''),
  ];

  Future<CommandResultDto> picks() => _send({'type': 'pick'});

  Future<CommandResultDto> passes() => _send({'type': 'pass'});

  Future<CommandResultDto> buries(String cards, {bool goingAlone = false}) =>
      _send({'type': 'bury', 'cards': cards.split(' '), 'chop': goingAlone});

  Future<CommandResultDto> stealsTheBlind() => _send({'type': 'steal'});

  Future<CommandResultDto> declinesTheSteal() =>
      _send({'type': 'declineSteal'});

  Future<CommandResultDto> plays(String card) =>
      _send({'type': 'playCard', 'card': card});

  /// Plays the first card this player may legally play.
  Future<CommandResultDto> playsAnyLegalCard() {
    final phase = latestView!.phase as TrickPlayPhaseViewDto;
    return plays(_codec.encodeCard(phase.legalCards.first));
  }

  /// Waits until this player has been shown a view satisfying [condition].
  Future<PlayerViewDto> sees(
    bool Function(PlayerViewDto view) condition, {
    String what = 'the expected view',
  }) {
    return waitFor(
      connection.changes,
      () => views.where(condition).firstOrNull,
      describe: () =>
          '$name never saw $what. Phases seen: ${phaseNames.join(', ')}',
    );
  }

  /// Waits until the latest view satisfies [condition].
  Future<PlayerViewDto> isShown(
    bool Function(PlayerViewDto view) condition, {
    String what = 'the expected view',
  }) {
    return waitFor(
      connection.changes,
      () {
        final view = latestView;
        return view != null && condition(view) ? view : null;
      },
      describe: () =>
          '$name is not shown $what. Last: ${phaseNames.lastOrNull}',
    );
  }

  Future<CommandResultDto> _send(Map<String, Object?> command) async {
    final id = connection.sendCommand(command);
    final reply = await waitFor(
      connection.changes,
      () => connection.messages
          .where((m) => m['type'] == 'result' && m['id'] == id)
          .firstOrNull,
      describe: () => '$name got no answer to $command.',
    );
    return _codec.decodeResult(reply['result'] as Map<String, Object?>)!;
  }
}
