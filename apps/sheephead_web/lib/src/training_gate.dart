import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';

import 'learner_merge.interface.dart';
import 'settings_store.interface.dart';
import 'training_sync.interface.dart';

/// Before training opens for a signed-in player, brings the account's
/// progress and the device's together, keeps the result in both, then
/// shows [child]. Signed out, or with the server out of reach, it shows
/// [child] with the device's progress alone.
class TrainingGate extends StatefulWidget {
  const TrainingGate({
    super.key,
    required this.device,
    required this.sync,
    required this.merge,
    required this.session,
    required this.child,
    this.wait = const Duration(seconds: 5),
  });

  final ISettingsStore device;
  final ITrainingSync sync;
  final ILearnerMerge merge;
  final String? session;

  /// Built only once the progress is in place.
  final Widget Function() child;

  /// How long to wait for the server before going on without it.
  final Duration wait;

  @override
  State<TrainingGate> createState() => _TrainingGateState();
}

class _TrainingGateState extends State<TrainingGate> {
  late bool _isReady = widget.session == null;

  @override
  void initState() {
    super.initState();
    if (widget.session case final session?) unawaited(_bringTogether(session));
  }

  Future<void> _bringTogether(String session) async {
    final account = await widget.sync
        .pull(session)
        .timeout(widget.wait, onTimeout: () => null);
    if (account != null) {
      final merged = widget.merge.merge(_device(), account);
      widget.device.save(jsonEncode(merged));
      unawaited(widget.sync.push(session, merged));
    }
    if (mounted) setState(() => _isReady = true);
  }

  Map<String, Object?> _device() {
    try {
      final json = jsonDecode(widget.device.load() ?? '{}');
      return json is Map<String, Object?> ? json : {};
    } on FormatException {
      return {};
    }
  }

  @override
  Widget build(BuildContext context) => _isReady
      ? widget.child()
      : const Scaffold(body: Center(child: CircularProgressIndicator()));
}
