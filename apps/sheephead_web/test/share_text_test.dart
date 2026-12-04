import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_web/src/daily_match.dto.dart';
import 'package:sheephead_web/src/share_text.dart';

const _match = DailyMatchDto(date: '2026-12-04', hands: 4);

DailyHandResultDto _hand(int points) => DailyHandResultDto(
  points: points,
  best: 10,
  ai: 2,
  novice: -4.5,
  seed: 1,
  seat: 0,
);

String _text(
  List<int> points, {
  int? place = 12,
  int? of = 80,
  int streak = 0,
}) => const ShareText().forDay(
  _match,
  DailyResultsDto(
    hands: [for (final p in points) _hand(p)],
    place: place,
    of: of,
    streak: streak,
  ),
);

void main() {
  test('a square for each hand: beat the AI, matched it, beat the novice, '
      'or not', () {
    // When
    final lines = _text([3, 2, -4, -5]).split('\n');

    // Then
    expect(lines[1], '⭐🟩🟨🟥');
  });

  test('a score equal to the novice is red', () {
    // When
    final lines = const ShareText()
        .forDay(
          const DailyMatchDto(date: '2026-12-04', hands: 1),
          const DailyResultsDto(
            hands: [
              DailyHandResultDto(
                points: -4,
                best: 10,
                ai: 2,
                novice: -4,
                seed: 1,
                seat: 0,
              ),
            ],
          ),
        )
        .split('\n');

    // Then
    expect(lines[1], '🟥');
  });

  test('it starts with the day, and ends with where to play', () {
    // When
    final lines = _text([1, 1, 1, 1]).split('\n');

    // Then
    expect(lines.first, 'Sheephead daily 2026-12-04');
    expect(lines.last, 'play.sheephead.club');
  });

  test('it gives the total and the place, never the cards', () {
    // When
    final lines = _text([2, -6, -3, -2]).split('\n');

    // Then
    expect(lines[2], '−9 · 12th of 80');
  });

  test('a streak is told once it is more than a day', () {
    // Then
    expect(_text([1, 1, 1, 1], streak: 1).split('\n')[2], '+4 · 12th of 80');
    expect(
      _text([1, 1, 1, 1], streak: 3).split('\n')[2],
      '+4 · 12th of 80 · 🔥3',
    );
  });

  test('without a place yet, just the total', () {
    // Then
    expect(_text([0, 0, 0, 0], place: null, of: null).split('\n')[2], '0');
  });

  test('anyone\'s squares for the day can be drawn, from their points', () {
    // Then
    expect(
      const ShareText().squares(
        [3, 2, -4, -5],
        [for (var i = 0; i < 4; i++) _hand(0)],
      ),
      '⭐🟩🟨🟥',
    );
  });
}
