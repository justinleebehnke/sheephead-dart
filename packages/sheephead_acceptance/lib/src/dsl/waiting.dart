import 'dart:async';

/// How long a spec waits for something to show up before failing.
const specTimeout = Duration(seconds: 5);

/// Waits until [isMet] holds, re-checking whenever [changes] fires. Never
/// sleeps. On timeout, fails with [describe]'s account of the last state.
Future<T> waitFor<T>(
  Stream<void> changes,
  T? Function() isMet, {
  required String Function() describe,
}) async {
  final immediate = isMet();
  if (immediate != null) return immediate;
  final done = Completer<T>();
  late StreamSubscription<void> subscription;
  subscription = changes.listen((_) {
    final value = isMet();
    if (value != null && !done.isCompleted) done.complete(value);
  });
  try {
    return await done.future.timeout(specTimeout);
  } on TimeoutException {
    throw StateError('Timed out after $specTimeout. ${describe()}');
  } finally {
    await subscription.cancel();
  }
}
