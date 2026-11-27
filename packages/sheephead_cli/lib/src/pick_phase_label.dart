import 'package:sheephead_engine/sheephead_engine.dart';

mixin PickPhaseLabel {
  String label(SeatedPlayer p) {
    final buf = StringBuffer('Player ${p.id.value}');
    if (p.isDealer) buf.write(' (D)');
    if (p.isStealer) {
      buf.write(' stole the blind');
    } else if (p.isRobbed) {
      buf.write(' picked (blind stolen)');
    } else if (p.isPicker) {
      if (p.isPartnerCardBuried) {
        buf.write(' picked (buried J♦)');
      } else if (p.isGoingAlone) {
        buf.write(' picked (chop)');
      } else {
        buf.write(' picked');
      }
    } else if (p.isDeclinedSteal) {
      buf.write(' declined steal');
    } else if (p.isPassed) {
      buf.write(' passed');
    }
    return buf.toString();
  }
}
