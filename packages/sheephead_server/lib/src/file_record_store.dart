import 'dart:convert';
import 'dart:io';

import 'record_store.interface.dart';

/// One JSON file per record in [_directory], written whole before it is
/// given its name, so a crash never leaves half a record. Read back in the
/// order of each record's [_timeKey].
class FileRecordStore implements IRecordStore {
  FileRecordStore(String path, {String timeKey = 'receivedAt'})
    : _directory = Directory(path),
      _timeKey = timeKey {
    _directory.createSync(recursive: true);
  }

  final Directory _directory;
  final String _timeKey;

  @override
  void add(String id, Map<String, Object?> record) {
    final temporary = File('${_directory.path}/$id.json.tmp');
    temporary.writeAsStringSync(jsonEncode(record), flush: true);
    temporary.renameSync('${_directory.path}/$id.json');
  }

  @override
  List<Map<String, Object?>> all() {
    final records = [
      for (final entity in _directory.listSync())
        if (entity is File && entity.path.endsWith('.json')) ?_read(entity),
    ];
    records.sort((a, b) => '${a[_timeKey]}'.compareTo('${b[_timeKey]}'));
    return records;
  }

  Map<String, Object?>? _read(File file) {
    try {
      final json = jsonDecode(file.readAsStringSync());
      return json is Map<String, Object?> ? json : null;
    } on FormatException {
      return null;
    }
  }
}
