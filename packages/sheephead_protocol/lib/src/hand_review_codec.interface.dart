import 'package:sheephead_engine/sheephead_engine.dart';

/// A reviewed hand on the wire.
abstract interface class IHandReviewCodec {
  Map<String, Object?> encode(HandReviewDto review);

  /// Null if [json] is not a reviewed hand.
  HandReviewDto? decode(Object? json);
}
