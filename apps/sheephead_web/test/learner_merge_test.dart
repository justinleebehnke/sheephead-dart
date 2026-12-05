import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_web/src/learner_merge.dart';

void main() {
  const merge = LearnerMerge();

  test('learners of either copy are all kept', () {
    // When
    final got = merge.merge(
      {
        'Ann': {'unlockAll': false, 'stars': <String, Object?>{}},
      },
      {
        'Bo': {'unlockAll': false, 'stars': <String, Object?>{}},
      },
    );

    // Then
    expect(got.keys, unorderedEquals(['Ann', 'Bo']));
  });

  test('each lesson keeps its best stars', () {
    // When
    final got = merge.merge(
      {
        'Ann': {
          'stars': {'trump-fail': 3, 'follow': 1},
        },
      },
      {
        'Ann': {
          'stars': {'follow': 2, 'trick': 1},
        },
      },
    );

    // Then
    expect((got['Ann']! as Map)['stars'], {
      'trump-fail': 3,
      'follow': 2,
      'trick': 1,
    });
  });

  test('unlock everything is on if either copy has it on', () {
    // When
    final got = merge.merge(
      {
        'Ann': {'unlockAll': false},
      },
      {
        'Ann': {'unlockAll': true},
      },
    );

    // Then
    expect((got['Ann']! as Map)['unlockAll'], isTrue);
  });

  test('malformed entries are left out, not fatal', () {
    // When
    final got = merge.merge(
      {'Ann': 'junk'},
      {
        'Ann': {
          'stars': {'follow': 'x', 'trick': 2},
        },
      },
    );

    // Then
    expect(got['Ann'], {
      'unlockAll': false,
      'stars': {'trick': 2},
    });
  });
}
