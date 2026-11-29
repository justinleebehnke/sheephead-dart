import '../advice.dto.dart';
import 'table_read.dto.dart';

/// One piece of playing knowledge. It recognises the situations it covers,
/// chooses the card, and explains why, so the same principle plays for the
/// computer and coaches a human.
abstract interface class IPlayPrinciple {
  /// The card to play and why, or null when this principle doesn't apply.
  AdviceDto? advise(TableReadDto read);
}
