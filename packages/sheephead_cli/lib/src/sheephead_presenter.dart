import 'dart:async';

import 'package:sheephead_engine/sheephead_engine.dart';

import 'game_client.interface.dart';
import 'game_phase.interface.dart';
import 'game_phase_factory.interface.dart';
import 'parse_result.dart';
import 'screen_frame.interface.dart';
import 'terminal_presenter.interface.dart';
import 'waiting_notice.interface.dart';

/// Paces the engine's snapshot stream for a human. The engine never waits:
/// one command can produce a run of snapshots. The presenter shows them as
/// they arrive until it reaches a result frame (a finished trick, a settled
/// hand, a passed-out deal), holds that on screen, and buffers everything
/// behind it until the player presses Enter.
class SheepheadPresenter implements ITerminalPresenter, IGameObserver {
  SheepheadPresenter(
    this._game,
    this._frame,
    this._phases,
    this._advisor,
    this._waiting,
  ) : _shown = _game.view {
    _phase = _phases.create(_shown);
    _game.addObserver(this);
    _seatWatch = _game.seatChanges.listen((_) => _emit());
    _emit();
  }

  final IGameClient _game;
  final IScreenFrame _frame;
  final IGamePhaseFactory _phases;
  final IAdvisor _advisor;
  final IWaitingNotice _waiting;
  late final StreamSubscription<void> _seatWatch;

  final List<PlayerViewDto> _buffered = [];
  final _controller = StreamController<String>();
  PlayerViewDto _shown;
  late IGamePhase _phase;

  @override
  Stream<String> get display => _controller.stream;

  @override
  void onChanged() {
    final view = _game.view;
    if (_isResultFrame(_shown)) {
      _buffered.add(view);
    } else {
      _show(view);
    }
  }

  @override
  void dispose() {
    _game.removeObserver(this);
    _seatWatch.cancel();
    _controller.close();
  }

  @override
  void submitLine(String line) {
    final seatAi = RegExp(r'^/ai\s+(\d+)$').firstMatch(line.trim());
    if (seatAi != null) {
      _game.seatAi(int.parse(seatAi.group(1)!)).then((result) {
        if (result case Rejected(:final reason)) _emit(message: reason);
      });
      return;
    }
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
        // causes arrive through onChanged.
        _game.submit(command).then((result) {
          if (result case Rejected(:final reason)) _emit(message: reason);
        });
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
      HandResultPhaseViewDto() ||
      LeasterResultPhaseViewDto() => true,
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
    if (_controller.isClosed) return;
    final waiting = _waiting.describe(_game.view, _game.seats);
    final content = _phase.buildContent(_shown);
    _controller.add(
      _frame.render(
        content: waiting == null ? content : '$content\n\n$waiting',
        error: message,
      ),
    );
  }
}
