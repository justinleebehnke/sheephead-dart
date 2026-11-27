import 'package:sheephead_engine/sheephead_engine.dart';

import 'game_phase.interface.dart';
import 'parse_result.dart';
import 'table_layout.dart';
import 'trick_phase_label.dart';

/// The settlement of a Leaster: who won, what everyone was paid, and the
/// blind that nobody took.
class LeasterResultPhase
    with TableLayout, TrickPhaseLabel
    implements IGamePhase {
  @override
  String buildContent(PlayerViewDto view) {
    final phase = view.phase as LeasterResultPhaseViewDto;
    final buffer = StringBuffer();
    buffer.writeln(center('Leaster Result'));
    buffer.writeln();

    final winner = phase.winnerId;
    buffer.writeln(
      center(switch (winner) {
        null => 'Tied for fewest points: no payout.',
        _ when winner == view.id => 'You win the Leaster!',
        _ => 'Player ${winner.value} wins the Leaster.',
      }),
    );
    buffer.writeln();

    for (final score in phase.results) {
      final name = score.id == view.id ? 'You' : 'Player ${score.id.value}';
      final hand = _signed(score.handPoints).padLeft(4);
      final total = '(total: ${_signed(score.runningTotal)})'.padLeft(14);
      buffer.writeln(center('${name.padRight(10)}    $hand pts    $total'));
    }
    buffer.writeln();
    buffer.writeln(
      center('The blind was ${phase.blind.map((c) => c.label).join(' ')}'),
    );
    buffer.writeln();
    buffer.write(center('Press Enter to continue'));
    return buffer.toString();
  }

  @override
  ParseResult interpret(String input) {
    if (input.trim().isEmpty) return const Advance();
    return const Unrecognized();
  }

  String _signed(int n) => n >= 0 ? '+$n' : '$n';
}
