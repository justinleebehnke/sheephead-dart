import 'cli_options.dto.dart';
import 'cli_table.dart';
import 'terminal_presenter.interface.dart';

abstract interface class ICliFactory {
  /// Deals the first hand and seats everyone. Throws [ArgumentError] when
  /// the options describe a game that cannot be dealt.
  CliTable createTable(CliOptionsDto options);

  /// Opens or joins a table on `options.server` and connects to it. Throws
  /// a `LobbyException` the player can read when the server says no.
  Future<ITerminalPresenter> createRemote(CliOptionsDto options);
}
