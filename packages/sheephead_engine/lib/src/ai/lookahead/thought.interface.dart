import '../advice.dto.dart';

/// One card decision being thought through. It works in small steps so a
/// caller can keep its screen alive between them, and stop whenever it likes.
abstract interface class IThought {
  /// Plays one card out through one imagined deal.
  void step();

  /// How many imagined deals every card has been played through.
  int get dealsTried;

  /// The best card so far; null until one deal is complete.
  AdviceDto? get advice;
}
