import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_web/src/settings_store.interface.dart';
import 'package:sheephead_web/src/synced_settings_store.dart';
import 'package:sheephead_web/src/training_sync.interface.dart';

class _FakeStore implements ISettingsStore {
  String? saved;

  @override
  String? load() => saved;

  @override
  void save(String json) => saved = json;
}

class _FakeSync implements ITrainingSync {
  final pushed = <(String, Map<String, Object?>)>[];

  @override
  Future<Map<String, Object?>?> pull(String session) async => null;

  @override
  Future<bool> push(String session, Map<String, Object?> progress) async {
    pushed.add((session, progress));
    return true;
  }
}

void main() {
  test('signed out, progress is kept on the device only', () {
    // Given
    final device = _FakeStore();
    final sync = _FakeSync();

    // When
    SyncedSettingsStore(device, sync, () => null).save('{"Ann":{}}');

    // Then
    expect(device.load(), '{"Ann":{}}');
    expect(sync.pushed, isEmpty);
  });

  test('signed in, progress is kept on the device and the account', () {
    // Given
    final device = _FakeStore();
    final sync = _FakeSync();

    // When
    SyncedSettingsStore(device, sync, () => 's1').save('{"Ann":{}}');

    // Then
    expect(device.load(), '{"Ann":{}}');
    expect(sync.pushed.single.$1, 's1');
    expect(sync.pushed.single.$2, {'Ann': <String, Object?>{}});
  });

  test('what is loaded is the device\'s copy', () {
    // Given
    final device = _FakeStore()..saved = '{"Bo":{}}';

    // Then
    expect(
      SyncedSettingsStore(device, _FakeSync(), () => 's1').load(),
      '{"Bo":{}}',
    );
  });
}
