import 'dart:convert';

import 'clock.interface.dart';
import 'record_store.interface.dart';
import 'training_desk.interface.dart';

/// Keeps players' training progress, one record per player (the latest
/// wins), held in memory and loaded from the store at start.
class TrainingDesk implements ITrainingDesk {
  TrainingDesk(this._store, this._clock) {
    for (final r in _store.all()) {
      if (r case {
        'email': final String email,
        'progress': final Map<String, Object?> progress,
      }) {
        _progress[email] = progress;
      }
    }
  }

  final IRecordStore _store;
  final IClock _clock;
  final _progress = <String, Map<String, Object?>>{};

  /// Far more than a household's learners and stars ever need.
  static const _largest = 64 * 1024;

  @override
  Map<String, Object?>? progressFor(String email) => _progress[email];

  @override
  bool save(String email, Object? progress) {
    if (progress is! Map<String, Object?>) return false;
    if (jsonEncode(progress).length > _largest) return false;
    _progress[email] = progress;
    // The id is the email, made safe for a file name, so new progress
    // replaces the old record.
    _store.add('training-${base64Url.encode(utf8.encode(email))}', {
      'email': email,
      'progress': progress,
      'at': _clock.now().toUtc().toIso8601String(),
    });
    return true;
  }
}
