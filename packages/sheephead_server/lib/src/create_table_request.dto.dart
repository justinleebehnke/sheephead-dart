import 'package:sheephead_engine/sheephead_engine.dart';

class CreateTableRequestDto {
  const CreateTableRequestDto({
    required this.rounds,
    this.seed,
    this.deal,
    this.aiSeats = const {},
  });

  final int rounds;

  /// Test hook: a fixed seed for every shuffle.
  final int? seed;

  /// Test hook: the first hand's cards in dealing order.
  final List<Card>? deal;

  /// Seat number → the AI that sits there.
  final Map<int, AiKind> aiSeats;
}
