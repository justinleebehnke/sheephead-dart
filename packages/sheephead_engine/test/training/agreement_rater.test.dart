import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

const _rater = AgreementRater(2);

void main() {
  test('agreeing every time earns three stars, however slow', () {
    // When
    final stars = _rater.stars(mistakes: 0, elapsed: const Duration(hours: 1));

    // Then
    expect(stars, 3);
  });

  test('up to the allowed differences earns two stars', () {
    // When
    final stars = _rater.stars(mistakes: 2, elapsed: Duration.zero);

    // Then
    expect(stars, 2);
  });

  test('more differences earn one star', () {
    // When
    final stars = _rater.stars(mistakes: 3, elapsed: Duration.zero);

    // Then
    expect(stars, 1);
  });

  test('one difference earns two stars', () {
    // When
    final stars = _rater.stars(mistakes: 1, elapsed: Duration.zero);

    // Then
    expect(stars, 2);
  });
}
