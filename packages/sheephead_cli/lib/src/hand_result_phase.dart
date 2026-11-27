import 'package:sheephead_engine/sheephead_engine.dart';

import 'game_phase.interface.dart';
import 'parse_result.dart';
import 'table_layout.dart';
import 'trick_phase_label.dart';

class HandResultPhase with TableLayout, TrickPhaseLabel implements IGamePhase {
  @override
  String buildContent(PlayerViewDto view) {
    final buffer = StringBuffer();

    buffer.writeln(center('Hand Result'));
    buffer.writeln();

    final phase = view.phase as HandResultPhaseViewDto;
    final results = phase.results;
    if (results.isNotEmpty) {
      final labels = results
          .map(
            (s) => s.id == view.id
                ? _selfLabel(view)
                : label(view.opponents.firstWhere((o) => o.id == s.id)),
          )
          .toList();

      final maxLabelLen = labels.fold(0, (m, l) => l.length > m ? l.length : m);

      for (var i = 0; i < results.length; i++) {
        final score = results[i];
        final hand = _signed(score.handPoints).padLeft(4);
        final total = '(total: ${_signed(score.runningTotal)})'.padLeft(14);
        final row = '${labels[i].padRight(maxLabelLen)}    $hand pts    $total';
        buffer.writeln(center(row));
      }
      buffer.writeln();

      buffer.writeln(
        center(
          'The picking side took ${phase.pickingSideCardPoints} card points.',
        ),
      );
      if (view.isDoublesHand) {
        buffer.writeln(center('Doubles hand: everything paid double.'));
      }
      if (phase.isNoTrickPenalty) {
        buffer.writeln(
          center('The picker took no trick: they pay everyone the penalty.'),
        );
      }
      if (phase.isTiedHand) {
        buffer.writeln(center('60/60: a round of doubles follows.'));
      }
      buffer.writeln();
    }

    buffer.write(center('Press Enter to continue'));

    return buffer.toString();
  }

  @override
  ParseResult interpret(String input) {
    if (input.trim().isEmpty) return const Advance();
    return const Unrecognized();
  }

  String _selfLabel(PlayerViewDto view) {
    final buf = StringBuffer('Player ${view.id.value}');
    if (view.isIDealer) buf.write(' (D)');
    if (view.isIStealer) {
      buf.write(' stole the blind');
    } else if (view.isIRobbed) {
      buf.write(' picked (blind stolen)');
    } else if (view.isIPicker) {
      if (view.isIGoingAlone) {
        buf.write(' picked (chop)');
      } else {
        buf.write(' picked');
      }
    } else if (view.isIPartner) {
      buf.write(' (partner)');
    }
    return buf.toString();
  }

  String _signed(int n) => n >= 0 ? '+$n' : '$n';
}
