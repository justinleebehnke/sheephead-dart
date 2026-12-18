/// [n] with its sign (+, a true minus, or ± for none) to [digits] places.
String signedScore(num n, [int digits = 0]) {
  final size = n.abs().toStringAsFixed(digits);
  if (n == 0) return '±$size';
  return n < 0 ? '−$size' : '+$size';
}

/// [n] as a plain score, with a true minus.
String plainScore(int n) => n < 0 ? '−${-n}' : '$n';
