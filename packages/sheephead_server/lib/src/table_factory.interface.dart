import 'create_table_request.dto.dart';
import 'game_table.interface.dart';

abstract interface class ITableFactory {
  /// Deals the first hand and seats any AIs, which act straight away.
  /// Throws [ArgumentError] for a request that cannot be dealt.
  IGameTable create(String code, CreateTableRequestDto request);

  /// Rebuilds a table from its saved record: the same deal, the same seats,
  /// and every accepted command replayed. Null for a record that cannot be
  /// read.
  IGameTable? restore(Map<String, Object?> record);
}
