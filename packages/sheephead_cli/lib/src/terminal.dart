import 'terminal_presenter.interface.dart';

/// Connects a presenter to a line-based input and an output sink.
class Terminal {
  Terminal(
    ITerminalPresenter presenter, {
    required void Function(String) output,
    required Stream<String> input,
  }) {
    final inputSubscription = input.listen(presenter.submitLine);
    presenter.display.listen(output, onDone: inputSubscription.cancel);
  }
}
