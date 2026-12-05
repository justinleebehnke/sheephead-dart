import 'learner_merge.interface.dart';

/// Merges `{"Ann": {"unlockAll": false, "stars": {"trump-fail": 3}}}`
/// copies; anything malformed in either is left out.
class LearnerMerge implements ILearnerMerge {
  const LearnerMerge();

  @override
  Map<String, Object?> merge(Map<String, Object?> a, Map<String, Object?> b) =>
      {
        for (final name in {...a.keys, ...b.keys})
          name: _learner(_entry(a[name]), _entry(b[name])),
      };

  Map<String, Object?> _learner(
    Map<String, Object?> a,
    Map<String, Object?> b,
  ) {
    final starsA = _stars(a['stars']);
    final starsB = _stars(b['stars']);
    return {
      'unlockAll': a['unlockAll'] == true || b['unlockAll'] == true,
      'stars': {
        for (final lesson in {...starsA.keys, ...starsB.keys})
          lesson: [
            starsA[lesson] ?? 0,
            starsB[lesson] ?? 0,
          ].reduce((x, y) => x > y ? x : y),
      },
    };
  }

  Map<String, Object?> _entry(Object? value) =>
      value is Map ? value.cast<String, Object?>() : const {};

  Map<String, int> _stars(Object? value) => {
    if (value is Map)
      for (final entry in value.entries)
        if (entry.key is String && entry.value is int)
          entry.key as String: entry.value as int,
  };
}
