import 'dart:math';

import 'seed_source.interface.dart';

class RandomSeedSource implements ISeedSource {
  const RandomSeedSource(this._random);

  final Random _random;

  @override
  int next() => _random.nextInt(1 << 32);
}
