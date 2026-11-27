import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:sheephead_cli/sheephead_cli.dart';

Future<void> main(List<String> arguments) async {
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
        await runSheephead(
          options,
          input: stdin.transform(utf8.decoder).transform(const LineSplitter()),
          output: stdout.write,
          seats: FileSeatStore(
            File(
              '${Platform.environment['HOME'] ?? Platform.environment['USERPROFILE'] ?? '.'}'
              '/.sheephead/seats.json',
            ),
          ),
        );
      } on ArgumentError catch (error) {
        stderr.writeln('${error.message}\n\n$cliUsage');
        exitCode = 64;
      } on LobbyException catch (error) {
        stderr.writeln(error.message);
        exitCode = 69;
      }
  }
}
