/// A trained network: one score per output for a list of input features.
abstract interface class INetwork {
  List<double> scores(List<double> input);
}
