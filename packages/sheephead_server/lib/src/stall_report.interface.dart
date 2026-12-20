/// Seats that let a timed decision run out at a table where nobody may
/// move for them.
abstract interface class IStallReport {
  /// Each seat that ran out of time, as it happens.
  Stream<int> get stalled;
}
