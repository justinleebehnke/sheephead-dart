import 'hand_analysis.dto.dart';

/// Finds what one seat could score in a stand-alone hand.
abstract interface class IHandOracle {
  HandAnalysisDto analyse(int seed, int seat);
}
