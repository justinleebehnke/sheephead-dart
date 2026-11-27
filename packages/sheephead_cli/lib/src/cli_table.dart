import 'package:sheephead_engine/sheephead_engine.dart';

import 'terminal_presenter.interface.dart';

/// A table ready to play: the human's presenter and the AI opponents, which
/// already observe the game but have not been prompted yet.
class CliTable {
  const CliTable({required this.presenter, required this.opponents});

  final ITerminalPresenter presenter;
  final List<IGameObserver> opponents;
}
