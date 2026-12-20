import 'package:sheephead_protocol/sheephead_protocol.dart';

import 'clock.interface.dart';
import 'turn_clock.interface.dart';
import 'turn_expiry.interface.dart';
import 'turn_timers.interface.dart';

/// Gives each decision [seconds]; when they run out, the expiry decides
/// what happens (at an ordinary table, the computer makes that one move). A player may ask once per decision for [extraSeconds] instead.
class TurnClock implements ITurnClock {
  TurnClock(
    this._timers,
    this._clock,
    this._expiry, {
    required this.seconds,
    this.extraSeconds = 60,
  });

  final ITurnTimers _timers;
  final IClock _clock;
  final ITurnExpiry _expiry;
  final int seconds;
  final int extraSeconds;

  int? _seat;
  DateTime _deadline = DateTime.utc(0);
  bool _isExtended = false;
  void Function()? _cancel;

  @override
  void rest(int? seat) {
    _cancel?.call();
    _cancel = null;
    _seat = seat;
    _isExtended = false;
    if (seat != null) _start(seat, seconds);
  }

  @override
  bool extend(int seat) {
    if (seat != _seat || _isExtended) return false;
    _cancel?.call();
    _isExtended = true;
    _start(seat, extraSeconds);
    return true;
  }

  @override
  TurnClockDto? get state {
    final seat = _seat;
    if (seat == null) return null;
    final left = _deadline.difference(_clock.now()).inMilliseconds;
    return TurnClockDto(
      seat: seat,
      secondsLeft: left <= 0 ? 0 : (left / 1000).ceil(),
      canExtend: !_isExtended,
    );
  }

  void _start(int seat, int duration) {
    _deadline = _clock.now().add(Duration(seconds: duration));
    _cancel = _timers.after(Duration(seconds: duration), () {
      _cancel = null;
      _expiry.expire(seat);
    });
  }
}
