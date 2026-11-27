import 'package:sheephead_engine/sheephead_engine.dart';

import 'game_phase.interface.dart';
import 'parse_result.dart';
import 'pick_phase_label.dart';
import 'table_layout.dart';

class AllPassPhase with TableLayout, PickPhaseLabel implements IGamePhase {
  @override
  String buildContent(PlayerViewDto view) {
    final buffer = StringBuffer();

    buffer.writeln(opponentTable(view));
    buffer.writeln();

    final phase = view.phase as AllPassPhaseViewDto;
    buffer.writeln(
      center(
        phase.isRedealDoubles
            ? 'Everyone passed — redealing as a doubles hand.'
            : 'Everyone passed — the hand is scrapped and redealt.',
      ),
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
}
