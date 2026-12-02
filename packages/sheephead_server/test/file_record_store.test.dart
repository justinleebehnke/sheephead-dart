import 'dart:io';

import 'package:sheephead_server/sheephead_server.dart';
import 'package:test/test.dart';

void main() {
  late Directory directory;
  late FileRecordStore store;

  setUp(() {
    directory = Directory.systemTemp.createTempSync('feedback-store');
    store = FileRecordStore(directory.path);
  });

  tearDown(() => directory.deleteSync(recursive: true));

  test('there are no reports at first', () {
    expect(store.all(), isEmpty);
  });

  test('a report is kept, and read back', () {
    // When
    store.add('r1', {'id': 'r1', 'comment': 'hello'});

    // Then
    expect(store.all(), [
      {'id': 'r1', 'comment': 'hello'},
    ]);
  });

  test('reports survive a restart', () {
    // Given
    store.add('r1', {'id': 'r1'});

    // When
    final reopened = FileRecordStore(directory.path);

    // Then
    expect(reopened.all(), [
      {'id': 'r1'},
    ]);
  });

  test('reports are read back oldest first', () {
    // Given
    store.add('b', {'id': 'b', 'receivedAt': '2026-12-02T10:00:00Z'});
    store.add('a', {'id': 'a', 'receivedAt': '2026-12-02T11:00:00Z'});

    // Then
    expect([for (final r in store.all()) r['id']], ['b', 'a']);
  });
}
