import 'dart:convert';

import 'settings_store.interface.dart';
import 'training_sync.interface.dart';

/// Keeps progress on the device and, while someone is signed in, with
/// their account too. The device copy is always kept, so training works
/// offline and without signing in.
class SyncedSettingsStore implements ISettingsStore {
  const SyncedSettingsStore(this._device, this._sync, this._session);

  final ISettingsStore _device;
  final ITrainingSync _sync;

  /// The signed-in session, or null.
  final String? Function() _session;

  @override
  String? load() => _device.load();

  @override
  void save(String json) {
    _device.save(json);
    final session = _session();
    if (session == null) return;
    try {
      final progress = jsonDecode(json);
      if (progress is Map<String, Object?>) _sync.push(session, progress);
    } on FormatException {
      return;
    }
  }
}
