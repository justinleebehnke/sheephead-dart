import 'create_table_request.dto.dart';
import 'game_table.interface.dart';
import 'table_factory.interface.dart';
import 'table_registry.interface.dart';
import 'token_source.interface.dart';

class TableRegistry implements ITableRegistry {
  TableRegistry(this._tables, this._tokens);

  final ITableFactory _tables;
  final ITokenSource _tokens;
  final Map<String, IGameTable> _byCode = {};

  @override
  IGameTable open(CreateTableRequestDto request) {
    var code = _tokens.tableCode();
    while (_byCode.containsKey(code)) {
      code = _tokens.tableCode();
    }
    return _byCode[code] = _tables.create(code, request);
  }

  @override
  IGameTable? find(String code) => _byCode[code.toUpperCase()];
}
