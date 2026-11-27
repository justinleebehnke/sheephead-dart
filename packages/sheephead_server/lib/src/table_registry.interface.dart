import 'create_table_request.dto.dart';
import 'game_table.interface.dart';

sealed class OpenResult {
  const OpenResult();
}

final class Opened extends OpenResult {
  const Opened(this.table);
  final IGameTable table;
}

/// The server is holding as many tables as it is allowed.
final class TooManyTables extends OpenResult {
  const TooManyTables();
}

/// The single owner of every table on the server.
abstract interface class ITableRegistry {
  /// Throws [ArgumentError] for a request that cannot be dealt.
  OpenResult open(CreateTableRequestDto request);

  /// Finding a table counts as using it, which keeps it alive.
  IGameTable? find(String code);

  /// Takes over a table rebuilt after a restart, as if just used.
  void adopt(IGameTable table);
}
