import 'dart:convert';
import 'dart:typed_data';

import 'package:sheephead_engine/src/ai/learned/mlp.dart';
import 'package:test/test.dart';

/// Packs layers as the exporter does: float32, weights input-major
/// (w[in][out]), then biases.
String _packed(List<(List<List<double>>, List<double>)> layers) {
  final values = <double>[
    for (final (w, b) in layers) ...[for (final row in w) ...row, ...b],
  ];
  final bytes = Float32List.fromList(values).buffer.asUint8List();
  return base64.encode(bytes);
}

void main() {
  test('a single layer is a weighted sum plus bias', () {
    // Given: 2 inputs, 1 output: 2·x0 + 3·x1 + 1.
    final mlp = Mlp.fromBase64(
      _packed([
        (
          [
            [2],
            [3],
          ],
          [1],
        ),
      ]),
      const [2, 1],
    );

    // When
    final out = mlp.scores([1, 2]);

    // Then
    expect(out, [9]);
  });

  test('hidden layers cut negatives to zero; the last layer does not', () {
    // Given: hidden = relu(x - 2), out = 3·hidden - 1.
    final mlp = Mlp.fromBase64(
      _packed([
        (
          [
            [1],
          ],
          [-2],
        ),
        (
          [
            [3],
          ],
          [-1],
        ),
      ]),
      const [1, 1, 1],
    );

    // When
    final low = mlp.scores([1]);
    final high = mlp.scores([4]);

    // Then
    expect(low, [-1], reason: 'relu(1 - 2) = 0, so only the bias is left');
    expect(high, [5]);
  });
}
