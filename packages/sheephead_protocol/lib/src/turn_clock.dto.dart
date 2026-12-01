/// A decision being timed: whose it is, the whole seconds left, and
/// whether they may still ask for more time.
class TurnClockDto {
  const TurnClockDto({
    required this.seat,
    required this.secondsLeft,
    required this.canExtend,
  });

  final int seat;
  final int secondsLeft;
  final bool canExtend;
}
