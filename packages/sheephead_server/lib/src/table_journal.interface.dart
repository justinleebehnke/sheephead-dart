import 'package:sheephead_engine/sheephead_engine.dart';

/// Writes down everything that happens at one table — who sat where and
/// every accepted command — so the table can be rebuilt after a restart.
abstract interface class ITableJournal {
  void recordJoin(int seat, String name, String token);
  void recordCommand(int seat, CommandDto command);

  /// A computer player took [seat] mid-game.
  void recordAi(int seat, AiKind kind);

  /// The computer started ([isOn]) or stopped playing [seat] for its
  /// player.
  void recordAutopilot(int seat, {required bool isOn});

  /// The table is gone for good: forget its record.
  void discard();

  /// The table as kept for study: its code, settings and who sat where,
  /// never a seat's secret token.
  Map<String, Object?> get forStudy;

  /// The game has been archived for study.
  bool get isArchived;
  void markArchived();
}
