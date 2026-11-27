import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:sheephead_cli/sheephead_cli.dart';

void main(List<String> arguments) {
  final parsed = const CliOptionsParser(
    CardParser(),
  ).parse(arguments, defaultSeed: Random().nextInt(1 << 31));
  switch (parsed) {
    case HelpRequested():
      stdout.writeln(cliUsage);
    case InvalidOptions(:final message):
      stderr.writeln('$message\n\n$cliUsage');
      exitCode = 64;
    case ValidOptions(:final options):
      try {
        runSheephead(
          options,
          input: stdin.transform(utf8.decoder).transform(const LineSplitter()),
          output: stdout.write,
        );
      } on ArgumentError catch (error) {
        stderr.writeln('${error.message}\n\n$cliUsage');
        exitCode = 64;
      }
  }
}
