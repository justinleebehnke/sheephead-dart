/// Schedules a callback; a seam so tests control time.
abstract interface class ITurnTimers {
  /// Calls [fire] once after [delay]. The returned function cancels it.
  void Function() after(Duration delay, void Function() fire);
}
