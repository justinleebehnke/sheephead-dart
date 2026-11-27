import 'dart:math';

import 'token_source.interface.dart';

class RandomTokenSource implements ITokenSource {
  const RandomTokenSource(this._random);

  final Random _random;

  // No 0/O or 1/I, so a code read aloud is not misheard.
  static const _codeLetters = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

  @override
  String token() => [
    for (var i = 0; i < 32; i++) _random.nextInt(16).toRadixString(16),
  ].join();

  @override
  String tableCode() => [
    for (var i = 0; i < 4; i++)
      _codeLetters[_random.nextInt(_codeLetters.length)],
  ].join();
}
