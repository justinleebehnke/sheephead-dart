import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_web/src/learner_merge.dart';
import 'package:sheephead_web/src/settings_store.interface.dart';
import 'package:sheephead_web/src/training_gate.dart';
import 'package:sheephead_web/src/training_sync.interface.dart';

class _FakeStore implements ISettingsStore {
  _FakeStore(this.saved);

  String? saved;

  @override
  String? load() => saved;

  @override
  void save(String json) => saved = json;
}

class _FakeSync implements ITrainingSync {
  _FakeSync(this.account);

  final Future<Map<String, Object?>?> account;
  final pushed = <Map<String, Object?>>[];

  @override
  Future<Map<String, Object?>?> pull(String session) => account;

  @override
  Future<bool> push(String session, Map<String, Object?> progress) async {
    pushed.add(progress);
    return true;
  }
}

Widget _gate(ISettingsStore device, ITrainingSync sync, String? session) =>
    MaterialApp(
      home: TrainingGate(
        device: device,
        sync: sync,
        merge: const LearnerMerge(),
        session: session,
        wait: const Duration(seconds: 1),
        child: () => Text('ready ${device.load()}'),
      ),
    );

const _ann = {
  'Ann': {
    'unlockAll': false,
    'stars': {'follow': 2},
  },
};
const _bo = {
  'Bo': {
    'unlockAll': false,
    'stars': {'trick': 3},
  },
};

void main() {
  testWidgets('signed out, training opens at once with the device\'s '
      'progress', (tester) async {
    // Given
    final sync = _FakeSync(Completer<Map<String, Object?>?>().future);

    // When
    await tester.pumpWidget(_gate(_FakeStore('{}'), sync, null));

    // Then
    expect(find.text('ready {}'), findsOneWidget);
  });

  testWidgets('signed in, the device and the account are brought together '
      'in both', (tester) async {
    // Given
    final device = _FakeStore(jsonEncode(_ann));
    final sync = _FakeSync(Future.value(_bo));

    // When
    await tester.pumpWidget(_gate(device, sync, 's1'));
    await tester.pump();

    // Then
    final merged = jsonDecode(device.load()!) as Map<String, Object?>;
    expect(merged.keys, unorderedEquals(['Ann', 'Bo']));
    expect(sync.pushed.single, merged);
    expect(find.textContaining('ready'), findsOneWidget);
  });

  testWidgets('with the server out of reach, training opens with the '
      'device\'s progress', (tester) async {
    // Given
    final device = _FakeStore(jsonEncode(_ann));
    final sync = _FakeSync(Completer<Map<String, Object?>?>().future);

    // When
    await tester.pumpWidget(_gate(device, sync, 's1'));
    final waiting = find.byType(CircularProgressIndicator).evaluate().length;
    await tester.pump(const Duration(seconds: 2));

    // Then
    expect(waiting, 1);
    expect(find.text('ready ${jsonEncode(_ann)}'), findsOneWidget);
    expect(sync.pushed, isEmpty);
  });
}
