import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The symbols the app's own fonts can draw beyond everyday text
/// (fonts/README.md).
bool _isShipped(int rune) =>
    (rune >= 0x2600 && rune <= 0x27BF) ||
    const {0x2B50, 0x1F3C6, 0x1F525, 0x1F389}.contains(rune);

/// In Roboto: Latin, dashes, quotes, the ellipsis, › and the minus sign.
bool _isEverydayText(int rune) =>
    rune < 0x180 || (rune >= 0x2013 && rune <= 0x203A) || rune == 0x2212;

/// The daily match's squares, drawn as tiles rather than text.
const _tiles = {0x1F7E9, 0x1F7E8, 0x1F7E5};

void main() {
  test('every symbol the app shows is in a font it ships with', () {
    // Given
    final sources = [
      for (final folder in ['lib', '../../packages/sheephead_engine/lib'])
        ...Directory(folder)
            .listSync(recursive: true)
            .whereType<File>()
            .where((f) => f.path.endsWith('.dart')),
    ];

    // When
    final missing = {
      for (final source in sources)
        for (final rune in source.readAsStringSync().runes)
          if (!_isEverydayText(rune) &&
              !_isShipped(rune) &&
              !_tiles.contains(rune))
            String.fromCharCode(rune),
    };

    // Then
    expect(missing, isEmpty);
  });
}
