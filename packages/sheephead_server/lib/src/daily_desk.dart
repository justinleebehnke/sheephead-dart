import 'package:sheephead_protocol/sheephead_protocol.dart';

import 'clock.interface.dart';
import 'daily_desk.interface.dart';
import 'record_store.interface.dart';

/// Days are kept by date. Today is the server's UTC date.
class DailyDesk implements IDailyDesk {
  DailyDesk(this._store, this._clock, this._codec, {String? adminToken})
    : _adminToken = adminToken;

  final IRecordStore _store;
  final IClock _clock;
  final IDailyDayCodec _codec;

  /// The maintainer's secret; with none set, nobody can upload.
  final String? _adminToken;

  @override
  bool upload(String token, Object? json) {
    final admin = _adminToken;
    if (admin == null || admin.isEmpty || token != admin) return false;
    final day = _codec.decodeDay(json);
    if (day == null) return false;
    _store.add(day.date, {
      ..._codec.encodeDay(day),
      'uploadedAt': _clock.now().toUtc().toIso8601String(),
    });
    return true;
  }

  @override
  Map<String, Object?>? todaysMatch() {
    final day = today();
    return day == null ? null : {'date': day.date, 'hands': day.hands.length};
  }

  @override
  DailyDayDto? today() => dayFor(_centralDate(_clock.now().toUtc()));

  @override
  DailyDayDto? dayFor(String date) {
    // Oldest first, so the last for a date is the latest upload.
    final records = _store.all().where((r) => r['date'] == date);
    return records.isEmpty ? null : _codec.decodeDay(records.last);
  }

  /// The date in US Central time: UTC−5 from 2 am on the second Sunday in
  /// March to 2 am on the first Sunday in November, UTC−6 otherwise.
  static String _centralDate(DateTime utc) {
    final summerStarts = _sunday(utc.year, 3, 2).add(const Duration(hours: 8));
    final summerEnds = _sunday(utc.year, 11, 1).add(const Duration(hours: 7));
    final isSummer = !utc.isBefore(summerStarts) && utc.isBefore(summerEnds);
    final local = utc.subtract(Duration(hours: isSummer ? 5 : 6));
    return local.toIso8601String().substring(0, 10);
  }

  /// The [nth] Sunday of [month], at midnight UTC.
  static DateTime _sunday(int year, int month, int nth) {
    final first = DateTime.utc(year, month);
    final toSunday = (DateTime.sunday - first.weekday) % 7;
    return first.add(Duration(days: toSunday + 7 * (nth - 1)));
  }
}
