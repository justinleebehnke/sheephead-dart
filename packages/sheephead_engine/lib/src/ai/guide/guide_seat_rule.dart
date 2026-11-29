import '../../card.dart';
import 'pick_patterns.interface.dart';
import 'seat_rule.interface.dart';

/// Strong hands are picked from any seat. A light hand is picked first in
/// line only if it can bleed trump from the opening lead; the dealer, last
/// in line, decides light hands from what the passes say about the blind.
class GuideSeatRule implements ISeatRule {
  const GuideSeatRule(this._patterns);

  final IPickPatterns _patterns;

  @override
  bool wouldPick(List<Card> hand, int position) {
    final pattern = _patterns.match(hand);
    if (pattern == null) return false;
    if (pattern.isStrong) return true;
    return position == 0 && _patterns.canBleedTrump(hand);
  }
}
