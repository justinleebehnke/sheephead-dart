import 'package:sheephead_protocol/sheephead_protocol.dart';

/// Chooses the hands for a day of the daily match.
abstract interface class IDayChooser {
  /// Looks at [count] seeds from [firstSeed] and returns the day for [date].
  DailyDayDto choose(String date, int firstSeed, int count);
}
