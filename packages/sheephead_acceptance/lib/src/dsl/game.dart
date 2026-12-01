import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';

import '../drivers/server_driver.dart';
import 'table.dart';

/// The entry point specs use: a running Sheephead server.
class Game {
  Game(Uri baseUri) : driver = ServerDriver(baseUri);

  final ServerDriver driver;
  final IProtocolCodec codec = const ProtocolCodec();

  /// Opens a table. [deal] stacks the first hand (a test hook the server
  /// only honours in test mode): the dealer's six cards, then each player's
  /// in seat order, then the blind. Seat 0 deals the first hand.
  Future<Table> createTable({
    String? deal,
    int? seed,
    int rounds = 1,
    Map<int, AiKind> aiSeats = const {},
    GameEndRule? gameEnd,
    AllPassRule? allPass,
    bool? cutDoubles,
    bool? tiedHandDoubles,
    bool? autoLastTrick,
    bool? autoLayDown,
    bool? allowObservers,
    bool? faceUp,
    int? turnSeconds,
    int? seats,
  }) async {
    final response = await driver.post('/tables', {
      'rounds': rounds,
      'deal': ?deal,
      'seed': ?seed,
      'gameEnd': ?gameEnd?.name,
      'allPass': ?allPass?.name,
      'cutDoubles': ?cutDoubles,
      'tiedHandDoubles': ?tiedHandDoubles,
      'autoLastTrick': ?autoLastTrick,
      'autoLayDown': ?autoLayDown,
      'allowObservers': ?allowObservers,
      'faceUp': ?faceUp,
      'turnSeconds': ?turnSeconds,
      'seats': ?seats,
      if (aiSeats.isNotEmpty)
        'aiSeats': {
          for (final entry in aiSeats.entries) '${entry.key}': entry.value.name,
        },
    });
    if (response.status != 201) {
      throw StateError('Could not create a table: ${response.body}');
    }
    return Table(response.body['code']! as String, driver, codec);
  }

  void close() => driver.close();
}
