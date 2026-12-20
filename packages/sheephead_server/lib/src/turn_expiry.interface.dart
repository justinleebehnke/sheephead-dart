/// What happens when a timed decision runs out of time.
abstract interface class ITurnExpiry {
  /// [seat] let their decision's time run out.
  void expire(int seat);
}
