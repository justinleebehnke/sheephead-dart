import 'dart:convert';

import 'clock.interface.dart';
import 'name_desk.interface.dart';
import 'record_store.interface.dart';

/// Keeps players' chosen names, one record per player (the latest wins),
/// held in memory and loaded from the store at start.
class NameDesk implements INameDesk {
  NameDesk(this._store, this._clock) {
    for (final r in _store.all()) {
      if (r case {'email': final String email, 'name': final String name}) {
        _names[email] = name;
      }
    }
  }

  final IRecordStore _store;
  final IClock _clock;
  final _names = <String, String>{};

  static const _shortest = 2;
  static const _longest = 20;

  @override
  String? nameFor(String email) => _names[email];

  @override
  bool choose(String email, Object? name) {
    if (name is! String) return false;
    final trimmed = name.trim();
    if (trimmed.length < _shortest || trimmed.length > _longest) return false;
    _names[email] = trimmed;
    // The id is the email, made safe for a file name, so a new name
    // replaces the old record.
    _store.add('name-${base64Url.encode(utf8.encode(email))}', {
      'email': email,
      'name': trimmed,
      'at': _clock.now().toUtc().toIso8601String(),
    });
    return true;
  }
}
