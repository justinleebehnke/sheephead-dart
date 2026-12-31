import 'hand_record.dto.dart';

/// The hands finished at one table. The hand being played is never among
/// them.
abstract interface class IHandLog {
  /// The finished hands still kept, first to last. A hand everyone passed is
  /// one.
  List<HandRecordDto> get finishedHands;

  /// The finished hand from deal [number]; null when it isn't over yet or is
  /// no longer kept.
  HandRecordDto? finishedHand(int number);
}
