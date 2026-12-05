/// The stages of "which card is stronger" (BACKLOG C.2), easiest first.
enum StrengthStage {
  /// One fail suit: A > 10 > K > 9.
  failSuit,

  /// Diamonds without queens, jacks or the 7: the same pattern.
  lowDiamonds,

  /// Jacks, and any jack beats any low diamond.
  jacks,

  /// Queens, and any queen beats any jack.
  queens,

  /// The 7♦ against every other trump.
  sevenOfDiamonds,

  /// The whole deck: trump against trump or fail, fail of one suit.
  mixed,

  /// Two trump at most two places apart: the close calls.
  trumpShowdown,
}
