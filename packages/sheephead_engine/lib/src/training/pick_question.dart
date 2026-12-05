import '../card.dart';

/// The levels of picking (BACKLOG C.6). Every level asks which of two hands
/// is the safer pick: picking is a judgement of risk, rarely a sure
/// yes or no.
enum PickLevel {
  /// Hands far apart, in the same order from every seat; the seat is not
  /// shown.
  basic,

  /// Each hand in a different seat, shown, and the seat changes the order:
  /// the later you choose, the less you need.
  intermediate,

  /// Close calls, all near the line in one seat shown: the AI's judgement.
  advanced,
}

/// One hand to rank, as the AI (v10) counts it in [seat] (0 first to
/// choose, 3 last). [values] is what each card of [hand] counts there.
typedef PickHand = ({
  List<Card> hand,
  int seat,
  int count,
  int need,
  List<int> values,
});

/// Two hands: which is the safer pick? [safestFirst] holds
/// indices into [hands] as the AI ranks them: by how far each count is
/// past (or short of) its seat's need. [scale] is the count in words.
typedef PickQuestion = ({
  List<PickHand> hands,
  bool isSeatShown,
  List<int> safestFirst,
  String scale,
});
