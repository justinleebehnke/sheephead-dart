import 'clock.interface.dart';
import 'create_table_request.dto.dart';
import 'game_table.interface.dart';
import 'table_factory.interface.dart';
import 'table_registry.interface.dart';
import 'token_source.interface.dart';

/// Holds the tables in memory. A table untouched for longer than [idleLimit]
/// is forgotten — finished games and abandoned ones alike — and at most
/// [maxTables] are held at once.
class TableRegistry implements ITableRegistry {
  TableRegistry(
    this._tables,
    this._tokens,
    this._clock, {
    required Duration idleLimit,
    required int maxTables,
  }) : _idleLimit = idleLimit,
       _maxTables = maxTables;

  final ITableFactory _tables;
  final ITokenSource _tokens;
  final IClock _clock;
  final Duration _idleLimit;
  final int _maxTables;
  final Map<String, IGameTable> _byCode = {};
  final Map<String, DateTime> _lastUsed = {};

  @override
  OpenResult open(CreateTableRequestDto request) {
    _forgetIdle();
    if (_byCode.length >= _maxTables) return const TooManyTables();
    var code = _tokens.tableCode();
    while (_byCode.containsKey(code)) {
      code = _tokens.tableCode();
    }
    final table = _byCode[code] = _tables.create(code, request);
    _lastUsed[code] = _clock.now();
    return Opened(table);
  }

  @override
  IGameTable? find(String code) {
    _forgetIdle();
    final key = code.toUpperCase();
    final table = _byCode[key];
    if (table != null) _lastUsed[key] = _clock.now();
    return table;
  }

  @override
  void adopt(IGameTable table) {
    _byCode[table.code] = table;
    _lastUsed[table.code] = _clock.now();
  }

  void _forgetIdle() {
    final cutoff = _clock.now().subtract(_idleLimit);
    final idle = [
      for (final MapEntry(:key, :value) in _lastUsed.entries)
        if (value.isBefore(cutoff) && _byCode[key]?.isKeptWhileIdle != true)
          key,
    ];
    for (final code in idle) {
      _byCode.remove(code)?.forget();
      _lastUsed.remove(code);
    }
  }
}
