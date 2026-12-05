/// Stars for a finished drill: one for finishing, two with no mistakes,
/// three with no mistakes inside the time limit.
abstract interface class IStarRater {
  int stars({required int mistakes, required Duration elapsed});
}
