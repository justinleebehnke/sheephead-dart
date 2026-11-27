import 'cli_options.dto.dart';
import 'cli_table.dart';

abstract interface class ICliFactory {
  /// Deals the first hand and seats everyone. Throws [ArgumentError] when
  /// the options describe a game that cannot be dealt.
  CliTable createTable(CliOptionsDto options);
}
