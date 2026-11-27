import 'dart:io';

import 'package:sheephead_server/sheephead_server.dart';
import 'package:test/test.dart';

void main() {
  late Directory directory;
  late FileTableStore store;

  setUp(() {
    directory = Directory.systemTemp.createTempSync('table-store');
    store = FileTableStore(directory.path);
  });

  tearDown(() => directory.deleteSync(recursive: true));

  test('a saved record is loaded back', () {
    // Given
    store.save('ABCD', {'code': 'ABCD', 'n': 1});

    // When
    final records = store.loadAll();

    // Then
    expect(records, [
      {'code': 'ABCD', 'n': 1},
    ]);
  });

  test('saving again replaces the record', () {
    // Given
    store.save('ABCD', {'n': 1});

    // When
    store.save('ABCD', {'n': 2});

    // Then
    expect(store.loadAll(), [
      {'n': 2},
    ]);
  });

  test('a deleted record is not loaded', () {
    // Given
    store.save('ABCD', {'n': 1});

    // When
    store.delete('ABCD');

    // Then
    expect(store.loadAll(), isEmpty);
  });

  test('an unreadable file is skipped', () {
    // Given
    File('${directory.path}/BAD.json').writeAsStringSync('{not json');
    store.save('GOOD', {'n': 1});

    // When
    final records = store.loadAll();

    // Then
    expect(records, [
      {'n': 1},
    ]);
  });

  test('records survive a new store on the same directory', () {
    // Given
    store.save('ABCD', {'n': 1});

    // When
    final reopened = FileTableStore(directory.path);

    // Then
    expect(reopened.loadAll(), hasLength(1));
  });
}
