import 'package:flutter_test/flutter_test.dart';

import '../tool/make_offline.dart';

const _template = "const build = '{{build}}';\nconst files = {{files}};";

void main() {
  test('lists what the app needs, the page itself as its address', () {
    // Given
    final files = {
      'main.dart.js': [1],
      'index.html': [2],
      'canvaskit/canvaskit.wasm': [3],
      'canvaskit/chromium/canvaskit.wasm': [4],
    };

    // When
    final script = offlineScript(_template, files);

    // Then
    expect(
      script,
      contains(
        'const files = ["./","canvaskit/canvaskit.wasm",'
        '"canvaskit/chromium/canvaskit.wasm","main.dart.js"];',
      ),
    );
  });

  test('leaves out what no visit loads', () {
    // Given
    final files = {
      for (final path in [
        '.last_build_id',
        'offline.js',
        'flutter.js',
        'flutter_service_worker.js',
        'canvaskit/skwasm.wasm',
        'canvaskit/experimental_webparagraph/canvaskit.js',
        'canvaskit/canvaskit.js.symbols',
      ])
        path: [1],
    };

    // When
    final script = offlineScript(_template, files);

    // Then
    expect(script, contains('const files = [];'));
  });

  test('changes with any file, so a new build replaces the old copy', () {
    // Given
    const before = {
      'main.dart.js': [1, 2],
    };
    const after = {
      'main.dart.js': [1, 3],
    };

    // When
    final scripts = {
      offlineScript(_template, before),
      offlineScript(_template, after),
    };

    // Then
    expect(scripts, hasLength(2));
  });

  test('is the same for the same build', () {
    // Given
    const files = {
      'main.dart.js': [1, 2],
    };

    // When
    final scripts = {
      offlineScript(_template, files),
      offlineScript(_template, files),
    };

    // Then
    expect(scripts, hasLength(1));
  });
}
