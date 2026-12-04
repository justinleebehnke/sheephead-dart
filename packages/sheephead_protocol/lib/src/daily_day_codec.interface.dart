import 'daily_day.dto.dart';

/// Reads and writes a daily-match day file. Decoding returns null for input
/// that is not a day.
abstract interface class IDailyDayCodec {
  Map<String, Object?> encodeDay(DailyDayDto day);
  DailyDayDto? decodeDay(Object? json);
}
