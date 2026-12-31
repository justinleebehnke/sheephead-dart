import 'package:sheephead_engine/sheephead_engine.dart';

/// Finished hands of one game, to look back through.
abstract interface class IHandReviews {
  /// The finished hand from deal [number] (a view's `dealNumber`); null if
  /// it can't be had.
  Future<HandReviewDto?> review(int number);
}
