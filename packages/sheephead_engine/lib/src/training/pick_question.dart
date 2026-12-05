import '../card.dart';

/// The levels of picking (BACKLOG C.6).
enum PickLevel {
  /// A clear pick or pass from every seat; the seat is not shown.
  basic,

  /// The seat decides: a clear answer in the seat shown, the other answer
  /// in some other seat.
  intermediate,

  /// Within 2 of the line in the seat shown: the AI's call, not a sure one.
  advanced,
}

/// A hand to pick or pass, as the AI (v10) would in [seat] (0 first to
/// choose, 3 last). [values] is what each card of [hand] counts there;
/// [scale] is the count in words, as the AI explains it.
typedef PickQuestion = ({
  List<Card> hand,
  int seat,
  bool isSeatShown,
  bool isPick,
  int count,
  int need,
  List<int> values,
  String scale,
});
