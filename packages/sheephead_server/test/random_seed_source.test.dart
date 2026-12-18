import 'dart:math';

import 'package:sheephead_server/sheephead_server.dart';
import 'package:test/test.dart';

void main() {
  test('seeds come from the random source, any 32-bit number', () {
    // Given
    final seeds = RandomSeedSource(Random(7));

    // When
    final drawn = [for (var i = 0; i < 50; i++) seeds.next()];

    // Then
    expect(drawn.toSet(), hasLength(50));
    expect(drawn.every((s) => s >= 0 && s < 1 << 32), isTrue);
  });
}
