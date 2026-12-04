import 'daily_day.dto.dart';
import 'daily_day_codec.interface.dart';

class DailyDayCodec implements IDailyDayCodec {
  const DailyDayCodec();

  @override
  Map<String, Object?> encodeDay(DailyDayDto day) => {
    'date': day.date,
    'aiVersion': day.aiVersion,
    'hands': [
      for (final h in day.hands)
        {
          'seed': h.seed,
          'seat': h.seat,
          'best': h.best,
          'ai': h.ai,
          'novice': h.novice,
        },
    ],
  };

  @override
  DailyDayDto? decodeDay(Object? json) {
    if (json is! Map) return null;
    final date = json['date'], version = json['aiVersion'];
    final hands = json['hands'];
    if (date is! String || version is! String || hands is! List) return null;
    final read = <DailyHandDto>[];
    for (final h in hands) {
      if (h is! Map) return null;
      final seed = h['seed'], seat = h['seat'], best = h['best'];
      final ai = h['ai'], novice = h['novice'];
      if (seed is! int || seat is! int || best is! int || ai is! int) {
        return null;
      }
      if (novice is! num) return null;
      read.add(
        DailyHandDto(
          seed: seed,
          seat: seat,
          best: best,
          ai: ai,
          novice: novice.toDouble(),
        ),
      );
    }
    return DailyDayDto(date: date, aiVersion: version, hands: read);
  }
}
