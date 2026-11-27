import 'package:sheephead_engine/sheephead_engine.dart';

mixin TableLayout {
  String opponentTable(PlayerViewDto view) {
    final left = view.opponents.firstWhere((o) => o.seat == RelativeSeat.left);
    final across = view.opponents.firstWhere(
      (o) => o.seat == RelativeSeat.across,
    );
    final right = view.opponents.firstWhere(
      (o) => o.seat == RelativeSeat.right,
    );

    final buf = StringBuffer();
    if (view.isLeaster) {
      buf.writeln(center('*** LEASTER: fewest points wins ***'));
      if (!view.isDoublesHand) buf.writeln();
    }
    if (view.isDoublesHand) {
      buf.writeln(center('*** DOUBLES HAND ***'));
      if (view.isCutCardDoubles) {
        buf.writeln(center('Cut: K♦ — a round of doubles begins'));
      }
      if (view.queuedDoublesHands > 0) {
        final count = view.queuedDoublesHands;
        buf.writeln(
          center(
            '$count more doubles ${count == 1 ? 'hand' : 'hands'} to come',
          ),
        );
      }
      buf.writeln();
    }
    buf.writeln(center(label(across)));
    if (across.cardPlayed != null) {
      buf.writeln(center(across.cardPlayed!.label));
    }
    buf.writeln();
    buf.write(leftRight(label(left), label(right)));
    final leftCard = left.cardPlayed?.label ?? '';
    final rightCard = right.cardPlayed?.label ?? '';
    if (leftCard.isNotEmpty || rightCard.isNotEmpty) {
      buf.writeln();
      buf.write(leftRight(leftCard, rightCard));
    }
    return buf.toString();
  }

  /// What the table knows about the viewer, or an empty string.
  String selfStatus(PlayerViewDto view) {
    final notes = [
      if (view.isIDealer) 'you deal',
      if (view.isIStealer)
        'you stole the blind'
      else if (view.isIRobbed)
        'your blind was stolen'
      else if (view.isIPicker)
        view.isIGoingAlone ? 'you picked (chop)' : 'you picked'
      else if (view.isIPartner)
        'you are the partner',
    ];
    return notes.isEmpty ? '' : '(${notes.join(', ')})';
  }

  String handLine(List<Card> hand) => hand.map((c) => c.label).join(', ');

  String label(SeatedPlayer p);

  String center(String s, {int width = 80}) {
    if (s.length >= width) return s;
    return ' ' * ((width - s.length) ~/ 2) + s;
  }

  String leftRight(String left, String right, {int width = 80}) {
    final gap = width - left.length - right.length;
    if (gap < 1) return '$left $right';
    return '$left${' ' * gap}$right';
  }
}
