import 'create_table_request.dto.dart';
import 'game_table.interface.dart';

abstract interface class ITableFactory {
  /// Deals the first hand and seats any AIs, which act straight away.
  /// Throws [ArgumentError] for a request that cannot be dealt.
  IGameTable create(String code, CreateTableRequestDto request);
}
