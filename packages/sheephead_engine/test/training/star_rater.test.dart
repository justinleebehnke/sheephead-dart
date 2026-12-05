import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

const _rater = StarRater(Duration(seconds: 40));

void main() {
  test('finishing with mistakes earns one star', () {
    // When
    final stars = _rater.stars(mistakes: 1, elapsed: Duration.zero);

    // Then
    expect(stars, 1);
  });

  test('no mistakes over the time limit earns two stars', () {
    // When
    final stars = _rater.stars(
      mistakes: 0,
      elapsed: const Duration(seconds: 41),
    );

    // Then
    expect(stars, 2);
  });

  test('no mistakes within the time limit earns three stars', () {
    // When
    final stars = _rater.stars(
      mistakes: 0,
      elapsed: const Duration(seconds: 40),
    );

    // Then
    expect(stars, 3);
  });

  test('no mistakes well inside the time limit earns three stars', () {
    // When
    final stars = _rater.stars(
      mistakes: 0,
      elapsed: const Duration(seconds: 12),
    );

    // Then
    expect(stars, 3);
  });

  test('mistakes cap the stars at one however fast', () {
    // When
    final stars = _rater.stars(mistakes: 3, elapsed: Duration.zero);

    // Then
    expect(stars, 1);
  });
}
