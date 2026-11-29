import '../../card.dart';
import 'pick_pattern.dto.dart';

abstract interface class IPickPatterns {
  /// The best pattern [hand] matches, or null for a hand not worth picking.
  PickPatternDto? match(List<Card> hand);

  /// Whether [hand] can lead trump at once and keep leading it: the first
  /// seat's advantage only counts with such a hand.
  bool canBleedTrump(List<Card> hand);
}
