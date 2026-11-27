import 'dart:async';

import 'package:sheephead_engine/sheephead_engine.dart';

import 'game_phase.interface.dart';
import 'game_phase_factory.interface.dart';
import 'parse_result.dart';
import 'screen_frame.interface.dart';
import 'terminal_presenter.interface.dart';

/// Paces the engine's snapshot stream for a human. The engine never waits:
/// one command can produce a run of snapshots. The presenter shows them as
/// they arrive until it reaches a result frame (a finished trick, a settled
/// hand, a passed-out deal), holds that on screen, and buffers everything
/// behind it until the player presses Enter.
class SheepheadPresenter implements ITerminalPresenter, IGameObserver {
  SheepheadPresenter(
    this._session,
    this._playerId,
    this._frame,
    this._phases,
    this._advisor,
  ) : _shown = _session.viewFor(_playerId) {
    _phase = _phases.create(_shown);
    _session.addObserver(this);
    _emit();
  }

  final IGameSession _session;
  final PlayerId _playerId;
  final IScreenFrame _frame;
  final IGamePhaseFactory _phases;
  final IAdvisor _advisor;

  final List<PlayerViewDto> _buffered = [];
  final _controller = StreamController<String>();
  PlayerViewDto _shown;
  late IGamePhase _phase;

  @override
  Stream<String> get display => _controller.stream;

  @override
  void onChanged() {
    final view = _session.viewFor(_playerId);
    if (_isResultFrame(_shown)) {
      _buffered.add(view);
    } else {
      _show(view);
    }
  }

  @override
  void dispose() {
    _session.removeObserver(this);
    _controller.close();
  }

  @override
  void submitLine(String line) {
    if (line.trim() == '?') {
      _emit(message: _hint());
      return;
    }
    switch (_phase.interpret(line)) {
      case Unrecognized():
        _emit(message: 'Unrecognized input: "$line"');
      case Quit():
        dispose();
      case Advance():
        _advance();
      case Submit(:final command):
        // An accepted command needs no handling here: the snapshots it
        // causes arrive through onChanged before submit returns.
        if (_session.submit(command) case Rejected(:final reason)) {
          _emit(message: reason);
        }
    }
  }

  /// Moves past the frame on screen: to the next result frame, or else to
  /// the newest snapshot. With nothing buffered, the same snapshot is shown
  /// again, which lets a decision that spans two screens move to its second.
  void _advance() {
    var next = _shown;
    while (_buffered.isNotEmpty) {
      next = _buffered.removeAt(0);
      if (_isResultFrame(next)) break;
    }
    _show(next);
  }

  void _show(PlayerViewDto view) {
    _shown = view;
    _phase = _phases.create(view);
    _emit();
  }

  /// A frame the engine passed straight through, and which therefore only
  /// stays on screen if the presenter holds it there.
  bool _isResultFrame(PlayerViewDto view) {
    return switch (view.phase) {
      AllPassPhaseViewDto() ||
      TrickResultPhaseViewDto() ||
      HandResultPhaseViewDto() => true,
      PickPhaseViewDto() ||
      BuryPhaseViewDto() ||
      StealPhaseViewDto() ||
      TrickPlayPhaseViewDto() ||
      GameResultPhaseViewDto() => false,
    };
  }

  String _hint() {
    final advice = _advisor.advise(_shown);
    if (advice == null) return 'No hint: there is nothing to decide here.';
    return ['Hint: ${advice.summary}.', ...advice.reasons].join('\n');
  }

  void _emit({String? message}) {
    _controller.add(
      _frame.render(content: _phase.buildContent(_shown), error: message),
    );
  }
}
