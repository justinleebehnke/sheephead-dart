import 'create_table_request.dto.dart';
import 'game_table.interface.dart';

/// The single owner of every table on the server.
abstract interface class ITableRegistry {
  /// Throws [ArgumentError] for a request that cannot be dealt.
  IGameTable open(CreateTableRequestDto request);
  IGameTable? find(String code);
}
