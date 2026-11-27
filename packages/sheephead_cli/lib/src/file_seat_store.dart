import 'dart:convert';
import 'dart:io';

import 'seat_store.interface.dart';

/// Keeps seat tokens in a small JSON file (by default ~/.sheephead/seats.json).
/// A missing or unreadable file just means no remembered seats.
class FileSeatStore implements ISeatStore {
  const FileSeatStore(this._file);

  final File _file;

  @override
  String? tokenFor(Uri server, String code) {
    final token = _read()[_key(server, code)];
    return token is String ? token : null;
  }

  @override
  void remember(Uri server, String code, String token) {
    final seats = _read()..[_key(server, code)] = token;
    try {
      _file.parent.createSync(recursive: true);
      _file.writeAsStringSync(jsonEncode(seats));
    } on FileSystemException {
      // Not remembering a seat is harmless.
    }
  }

  String _key(Uri server, String code) => '${server.origin} $code';

  Map<String, Object?> _read() {
    try {
      final json = jsonDecode(_file.readAsStringSync());
      return json is Map<String, Object?> ? json : {};
    } on Object {
      return {};
    }
  }
}
