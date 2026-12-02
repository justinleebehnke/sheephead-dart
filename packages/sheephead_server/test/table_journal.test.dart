import 'package:sheephead_protocol/sheephead_protocol.dart';
import 'package:sheephead_server/sheephead_server.dart';
import 'package:test/test.dart';

class _FakeStore implements ITableStore {
  final saved = <String, Map<String, Object?>>{};
  @override
  void save(String code, Map<String, Object?> record) => saved[code] = record;
  @override
  List<Map<String, Object?>> loadAll() => saved.values.toList();
  @override
  void delete(String code) => saved.remove(code);
}

void main() {
  late _FakeStore store;
  late TableJournal journal;

  setUp(() {
    store = _FakeStore();
    journal = TableJournal(store, const ProtocolCodec(), {
      'code': 'ABCD',
      'request': {'seed': 7},
    });
  });

  test('the table for study names who sat where, never their tokens', () {
    // Given
    journal.recordJoin(0, 'Alice', 'secret-token');

    // When
    final study = journal.forStudy;

    // Then
    expect(study, {
      'code': 'ABCD',
      'request': {'seed': 7},
      'seats': [
        {'seat': 0, 'name': 'Alice'},
      ],
    });
  });

  test('a table is not archived until it is marked so', () {
    expect(journal.isArchived, isFalse);
  });

  test('being archived is saved, so a restart does not archive it again', () {
    // When
    journal.markArchived();

    // Then
    final reopened = TableJournal(
      store,
      const ProtocolCodec(),
      store.saved['ABCD']!,
    );
    expect(reopened.isArchived, isTrue);
  });
}
