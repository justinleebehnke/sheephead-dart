import '../command.dto.dart';
import '../player_view.dto.dart';

/// One state a hand moved through, as someone watching it all face up saw
/// it, and the move that led to it.
class HandFrameDto {
  const HandFrameDto({required this.table, this.move, this.seenBefore});

  /// The spectator's view: every hand is open in it.
  final PlayerViewDto table;

  /// What was just done; null when the game moved on by itself.
  final CommandDto? move;

  /// What whoever made [move] saw as they decided.
  final PlayerViewDto? seenBefore;
}

/// A finished hand, from the deal to its result. Open cards for everyone:
/// never hand a player the record of a hand still being played.
class HandRecordDto {
  const HandRecordDto({required this.number, required this.frames});

  /// The game's deal this was, from 1 (a view's `dealNumber`).
  final int number;
  final List<HandFrameDto> frames;
}
