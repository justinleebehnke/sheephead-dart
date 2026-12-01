/// Who plays a hand, and in what order. At a table with one more seat than a
/// hand needs, the dealer sits the hand out.
abstract interface class ISeatOrder {
  /// The seats playing the hand [dealer] deals, in turn order from the
  /// dealer's left.
  List<int> playing({required int dealer});

  /// Whether [seat] sits out the hand [dealer] deals.
  bool isSittingOut(int seat, {required int dealer});

  /// The playing seat after [seat], passing over a sitting dealer.
  int next(int seat, {required int dealer});

  /// The last seat to pick, and the last dealt to: the dealer, or the player
  /// on a sitting dealer's right.
  int last({required int dealer});
}
