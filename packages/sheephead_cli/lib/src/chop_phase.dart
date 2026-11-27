import 'package:sheephead_engine/sheephead_engine.dart';

import 'bury_selection.dart';
import 'game_phase.interface.dart';
import 'parse_result.dart';
import 'pick_phase_label.dart';
import 'table_layout.dart';

class ChopPhase with TableLayout, PickPhaseLabel implements IGamePhase {
  ChopPhase(this._selection, this._playerId);

  final BurySelection _selection;
  final PlayerId _playerId;

  @override
  String buildContent(PlayerViewDto view) {
    final buffer = StringBuffer();

    buffer.writeln(opponentTable(view));
    buffer.writeln();

    if (view.hand.isNotEmpty) {
      buffer.writeln(center(handLine(view.hand)));
      buffer.writeln();
    }

    final announced = (view.phase as BuryPhaseViewDto).announcedBuryCards;
    final needsAnnouncing = [
      for (final card in _selection.cards ?? const <Card>[])
        if (announced.contains(card)) card.label,
    ];
    if (needsAnnouncing.isEmpty) {
      buffer.writeln(center('Would you like to chop (go alone)? [y/N]'));
    } else {
      buffer.writeln(
        center(
          'Burying ${needsAnnouncing.join(' and ')} means going alone. '
          'Announce it? [y/N]',
        ),
      );
    }
    buffer.write(center('(b = choose different cards)'));

    return buffer.toString();
  }

  @override
  ParseResult interpret(String input) {
    final cards = _selection.cards!;
    switch (input.trim().toLowerCase()) {
      case 'b':
        _selection.cards = null;
        return const Advance();
      case 'y':
        return Submit(
          BuryCommandDto(playerId: _playerId, cards: cards, chop: true),
        );
      case 'n':
      case '':
        return Submit(
          BuryCommandDto(playerId: _playerId, cards: cards, chop: false),
        );
      default:
        return const Unrecognized();
    }
  }
}
