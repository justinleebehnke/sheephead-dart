/// What decided a hand's score.
typedef SettlementInput = ({
  /// The picking side's card points, the bury included.
  int sidePoints,

  /// Tricks the picking side took, of [allTricks].
  int sideTricks,
  int allTricks,

  /// Tricks the picker (or stealer) took personally.
  int declarerTricks,

  /// False when the picker (or stealer) played alone.
  bool hasPartner,
  bool isDoubles,
});

/// What each role gets: the picker (or stealer), the partner (null when
/// alone) and each defender. [perDefender] is what each defender pays
/// before the no-trick penalty (negative: receives).
typedef Settlement = ({
  int declarer,
  int? partner,
  int defender,
  int perDefender,
});

/// The house payout table, as arithmetic on a hand's result.
abstract interface class IHandSettlement {
  Settlement settle(SettlementInput input);
}
