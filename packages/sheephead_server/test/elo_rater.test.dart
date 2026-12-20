import 'package:sheephead_server/sheephead_server.dart';
import 'package:test/test.dart';

void main() {
  const rater = EloRater();

  test('equal players: first gains what last loses, the middle evens out', () {
    // When
    final after = rater.rate([1500, 1500, 1500, 1500], [1, 2, 3, 4]);

    // Then
    expect(after.map((r) => r.round()), [1516, 1505, 1495, 1484]);
  });

  test('the ratings at a table add up the same before and after', () {
    // When
    final after = rater.rate([1600, 1450, 1500, 1520, 1380], [3, 1, 5, 2, 4]);

    // Then
    expect(after.reduce((a, b) => a + b), closeTo(7450, 1e-9));
  });

  test('beating a stronger player gains more than beating a weaker one', () {
    // When
    final upset = rater.rate([1400, 1600, 1500, 1500], [1, 2, 3, 4]);
    final expected = rater.rate([1600, 1400, 1500, 1500], [1, 2, 3, 4]);

    // Then
    expect(upset[0] - 1400, greaterThan(expected[0] - 1600));
  });

  test('players tied for a place split it', () {
    // When
    final after = rater.rate([1500, 1500, 1500, 1500], [1, 1, 3, 3]);

    // Then
    expect(after[0], after[1]);
    expect(after[2], after[3]);
    expect(after[0], greaterThan(1500));
  });
}
