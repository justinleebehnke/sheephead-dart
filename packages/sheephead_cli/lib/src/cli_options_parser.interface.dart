import 'cli_options.dto.dart';

sealed class ParsedOptions {
  const ParsedOptions();
}

final class ValidOptions extends ParsedOptions {
  const ValidOptions(this.options);
  final CliOptionsDto options;
}

/// The arguments could not be used; [message] says why.
final class InvalidOptions extends ParsedOptions {
  const InvalidOptions(this.message);
  final String message;
}

/// `--help` was asked for.
final class HelpRequested extends ParsedOptions {
  const HelpRequested();
}

abstract interface class ICliOptionsParser {
  /// [defaultSeed] is used when no `--seed` is given.
  ParsedOptions parse(List<String> arguments, {required int defaultSeed});
}
