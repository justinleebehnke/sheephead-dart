import 'dart:convert';

import 'learner_book.interface.dart';
import 'settings_store.interface.dart';

/// Keeps the learners as JSON in [ISettingsStore]:
/// `{"Ann": {"unlockAll": false, "stars": {"trump-fail": 3}}}`.
class LearnerBook implements ILearnerBook {
  LearnerBook(this._store, this._lessons, {this._optional = const {}})
    : _data = _read(_store);

  final ISettingsStore _store;

  /// Lesson ids in path order.
  final List<String> _lessons;

  /// Lessons that never hold back the ones after them.
  final Set<String> _optional;
  final Map<String, Map<String, dynamic>> _data;

  static Map<String, Map<String, dynamic>> _read(ISettingsStore store) {
    try {
      final json = jsonDecode(store.load() ?? '{}') as Map<String, dynamic>;
      return {
        for (final entry in json.entries)
          entry.key: Map<String, dynamic>.from(entry.value as Map),
      };
    } on Object {
      return {};
    }
  }

  void _save() => _store.save(jsonEncode(_data));

  Map<String, dynamic> _starsOf(String learner) =>
      (_data[learner]?['stars'] as Map?)?.cast<String, dynamic>() ?? {};

  @override
  List<String> get learners => _data.keys.toList();

  @override
  void add(String name) {
    _data.putIfAbsent(
      name,
      () => {'unlockAll': false, 'stars': <String, dynamic>{}},
    );
    _save();
  }

  @override
  void remove(String name) {
    _data.remove(name);
    _save();
  }

  @override
  int stars(String learner, String lesson) =>
      (_starsOf(learner)[lesson] as int?) ?? 0;

  @override
  void record(String learner, String lesson, int stars) {
    if (stars <= this.stars(learner, lesson)) return;
    final entry = _data[learner];
    if (entry == null) return;
    entry['stars'] = {..._starsOf(learner), lesson: stars};
    _save();
  }

  @override
  bool isUnlocked(String learner, String lesson) {
    final index = _lessons.indexOf(lesson);
    if (index <= 0 || isUnlockAll(learner)) return true;
    // Earned once, open for good: a lesson added before it later must not
    // lock it away again.
    if (stars(learner, lesson) > 0) return true;
    final before = _lessons
        .sublist(0, index)
        .lastWhere((l) => !_optional.contains(l), orElse: () => '');
    return before.isEmpty || stars(learner, before) >= 2;
  }

  @override
  bool isUnlockAll(String learner) =>
      (_data[learner]?['unlockAll'] as bool?) ?? false;

  @override
  void setUnlockAll(String learner, {required bool isOn}) {
    final entry = _data[learner];
    if (entry == null) return;
    entry['unlockAll'] = isOn;
    _save();
  }

  @override
  void reset(String learner) {
    if (!_data.containsKey(learner)) return;
    _data[learner] = {'unlockAll': false, 'stars': <String, dynamic>{}};
    _save();
  }
}
