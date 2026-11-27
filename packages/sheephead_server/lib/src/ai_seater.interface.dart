import 'package:sheephead_engine/sheephead_engine.dart';

/// Puts a computer player into a seat of a game in progress. It acts at once
/// if the game is waiting on that seat.
abstract interface class IAiSeater {
  void seat(int seat, AiKind kind);
}
