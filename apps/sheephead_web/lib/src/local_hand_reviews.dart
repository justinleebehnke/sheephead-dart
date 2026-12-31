import 'package:sheephead_engine/sheephead_engine.dart';

import 'hand_reviews.interface.dart';

/// The finished hands of a game running in the browser.
class LocalHandReviews implements IHandReviews {
  const LocalHandReviews(this._log, this._reviewer);
  final IHandLog _log;
  final IHandReviewer _reviewer;

  @override
  Future<HandReviewDto?> review(int number) async {
    final hand = _log.finishedHand(number);
    return hand == null ? null : _reviewer.review(hand);
  }
}
