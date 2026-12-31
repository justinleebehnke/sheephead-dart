import 'hand_record.dto.dart';
import 'hand_review.dto.dart';

/// Turns a finished hand into steps to go through, with the AI's opinion on
/// every decision.
abstract interface class IHandReviewer {
  HandReviewDto review(HandRecordDto hand);
}
