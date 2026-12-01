import 'dart:convert';
import 'dart:typed_data';

import 'network.interface.dart';

/// A plain multi-layer perceptron: each layer a weighted sum plus bias, with
/// negatives cut to zero between layers (ReLU) but not after the last.
class Mlp implements INetwork {
  Mlp._(this._layers);

  /// Reads the packed form `tool/export_network.py` writes: little-endian
  /// float32, per layer the weights input-major then the biases. [sizes]
  /// are the layer widths, input first.
  factory Mlp.fromBase64(String packed, List<int> sizes) {
    final bytes = ByteData.sublistView(base64.decode(packed));
    var at = 0;
    double next() {
      final value = bytes.getFloat32(at, Endian.little);
      at += 4;
      return value;
    }

    return Mlp._([
      for (var l = 0; l + 1 < sizes.length; l++)
        (
          ins: sizes[l],
          weights: Float32List.fromList([
            for (var k = 0; k < sizes[l] * sizes[l + 1]; k++) next(),
          ]),
          biases: Float32List.fromList([
            for (var k = 0; k < sizes[l + 1]; k++) next(),
          ]),
        ),
    ]);
  }

  final List<({int ins, Float32List weights, Float32List biases})> _layers;

  @override
  List<double> scores(List<double> input) {
    var h = input;
    for (var l = 0; l < _layers.length; l++) {
      final (:ins, :weights, :biases) = _layers[l];
      final outs = biases.length;
      final out = Float64List.fromList(biases);
      // Input-major: most features are zero, so skip them.
      for (var j = 0; j < ins; j++) {
        final x = h[j];
        if (x == 0) continue;
        final base = j * outs;
        for (var i = 0; i < outs; i++) {
          out[i] += weights[base + i] * x;
        }
      }
      if (l < _layers.length - 1) {
        for (var i = 0; i < outs; i++) {
          if (out[i] < 0) out[i] = 0;
        }
      }
      h = out;
    }
    return h;
  }
}
