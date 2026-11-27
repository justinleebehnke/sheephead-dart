import 'dart:convert';
import 'dart:io';

import 'table_store.interface.dart';

/// One JSON file per table in [_directory]. Each save writes a temporary
/// file and renames it over the old one, so a crash mid-write never leaves
/// a half-written record.
class FileTableStore implements ITableStore {
  FileTableStore(String path) : _directory = Directory(path) {
    _directory.createSync(recursive: true);
  }

  final Directory _directory;

  File _file(String code) => File('${_directory.path}/$code.json');

  @override
  void save(String code, Map<String, Object?> record) {
    final temporary = File('${_directory.path}/$code.json.tmp');
    temporary.writeAsStringSync(jsonEncode(record), flush: true);
    temporary.renameSync(_file(code).path);
  }

  @override
  List<Map<String, Object?>> loadAll() => [
    for (final entity in _directory.listSync())
      if (entity is File && entity.path.endsWith('.json')) ?_read(entity),
  ];

  Map<String, Object?>? _read(File file) {
    try {
      final json = jsonDecode(file.readAsStringSync());
      return json is Map<String, Object?> ? json : null;
    } on FormatException {
      return null;
    }
  }

  @override
  void delete(String code) {
    final file = _file(code);
    if (file.existsSync()) file.deleteSync();
  }
}
