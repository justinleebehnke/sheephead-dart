import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_web/src/learner_book.dart';
import 'package:sheephead_web/src/settings_store.interface.dart';

class _FakeStore implements ISettingsStore {
  String? saved;

  @override
  String? load() => saved;

  @override
  void save(String json) => saved = json;
}

LearnerBook _book([_FakeStore? store]) =>
    LearnerBook(store ?? _FakeStore(), const ['one', 'two', 'three']);

void main() {
  test('a new device has no learners', () {
    // Then
    expect(_book().learners, isEmpty);
  });

  test('learners are listed in the order they were added', () {
    // Given
    final book = _book();

    // When
    book.add('Ann');
    book.add('Ben');

    // Then
    expect(book.learners, ['Ann', 'Ben']);
  });

  test('adding a name twice keeps one learner', () {
    // Given
    final book = _book()..add('Ann');

    // When
    book.add('Ann');

    // Then
    expect(book.learners, ['Ann']);
  });

  test('a lesson not yet played has no stars', () {
    // Given
    final book = _book()..add('Ann');

    // Then
    expect(book.stars('Ann', 'one'), 0);
  });

  test('the best stars for a lesson are kept', () {
    // Given
    final book = _book()..add('Ann');

    // When
    book.record('Ann', 'one', 3);
    book.record('Ann', 'one', 1);

    // Then
    expect(book.stars('Ann', 'one'), 3);
  });

  test('each learner has their own stars', () {
    // Given
    final book = _book()
      ..add('Ann')
      ..add('Ben');

    // When
    book.record('Ann', 'one', 3);

    // Then
    expect(book.stars('Ben', 'one'), 0);
  });

  test('only the first lesson is open to a new learner', () {
    // Given
    final book = _book()..add('Ann');

    // Then
    expect(
      [book.isUnlocked('Ann', 'one'), book.isUnlocked('Ann', 'two')],
      [true, false],
    );
  });

  test('one star does not open the next lesson', () {
    // Given
    final book = _book()..add('Ann');

    // When
    book.record('Ann', 'one', 1);

    // Then
    expect(book.isUnlocked('Ann', 'two'), isFalse);
  });

  test('two stars open the next lesson, and only that one', () {
    // Given
    final book = _book()..add('Ann');

    // When
    book.record('Ann', 'one', 2);

    // Then
    expect(
      [book.isUnlocked('Ann', 'two'), book.isUnlocked('Ann', 'three')],
      [true, false],
    );
  });

  test('a lesson already earned stays open, even behind a new lesson', () {
    // Given
    final book = _book()..add('Ann');

    // When
    book.record('Ann', 'three', 2);

    // Then
    expect(book.isUnlocked('Ann', 'three'), isTrue);
  });

  test('unlock everything opens every lesson', () {
    // Given
    final book = _book()..add('Ann');

    // When
    book.setUnlockAll('Ann', isOn: true);

    // Then
    expect(book.isUnlocked('Ann', 'three'), isTrue);
  });

  test('a reset learner starts over', () {
    // Given
    final book = _book()..add('Ann');
    book.record('Ann', 'one', 3);
    book.setUnlockAll('Ann', isOn: true);

    // When
    book.reset('Ann');

    // Then
    expect(
      [book.stars('Ann', 'one'), book.isUnlocked('Ann', 'two')],
      [0, false],
    );
  });

  test('a removed learner is gone', () {
    // Given
    final book = _book()
      ..add('Ann')
      ..add('Ben');

    // When
    book.remove('Ann');

    // Then
    expect(book.learners, ['Ben']);
  });

  test('learners and stars are remembered on the device', () {
    // Given
    final store = _FakeStore();
    _book(store)
      ..add('Ann')
      ..record('Ann', 'one', 2);

    // When
    final again = _book(store);

    // Then
    expect([...again.learners, again.stars('Ann', 'one')], ['Ann', 2]);
  });

  test('unreadable saved data starts fresh', () {
    // Given
    final store = _FakeStore()..saved = 'not json';

    // Then
    expect(_book(store).learners, isEmpty);
  });

  test('an optional lesson does not hold back the lesson after it', () {
    // Given
    final book = LearnerBook(
      _FakeStore(),
      const ['one', 'extra', 'two'],
      optional: const {'extra'},
    )..add('Ann');

    // When
    book.record('Ann', 'one', 2);

    // Then
    expect(
      [book.isUnlocked('Ann', 'extra'), book.isUnlocked('Ann', 'two')],
      [true, true],
    );
  });
}
