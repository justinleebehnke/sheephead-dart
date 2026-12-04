import 'package:sheephead_protocol/sheephead_protocol.dart';

/// Keeps the days of the daily match the maintainer uploads, and tells
/// players today's match.
abstract interface class IDailyDesk {
  /// Keeps [json] as a day if [token] is the maintainer's and it is a day;
  /// a day uploaded again replaces the earlier one. Whether it was taken.
  bool upload(String token, Object? json);

  /// Today's match as players may see it before playing: its date and how
  /// many hands, never its seeds or scores. Null when there is none.
  Map<String, Object?>? todaysMatch();

  /// Today's whole day, for the server's own use; null if none.
  DailyDayDto? today();

  /// The whole day for [date], for the server's own use; null if none.
  DailyDayDto? dayFor(String date);
}
