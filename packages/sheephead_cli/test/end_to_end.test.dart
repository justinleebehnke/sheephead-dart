import 'dart:async';

import 'package:sheephead_cli/sheephead_cli.dart';
import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

/// Runs the real composition root with scripted input and collects what it
/// prints. Proves the wiring in `runSheephead` and `main`.
Future<String> play(CliOptionsDto options, List<String> lines) async {
  final output = StringBuffer();
  final input = StreamController<String>();
  await runSheephead(
    options,
    input: input.stream,
    output: output.write,
    seats: _NoSeats(),
  );
  for (final line in lines) {
    await Future<void>.delayed(Duration.zero);
    input.add(line);
  }
  await Future<void>.delayed(Duration.zero);
  await input.close();
  return output.toString();
}

/// You (seat 0) deal; seat 1 picks first. Seat 1 holds Q♣ 7♦…, and you hold
/// nothing — so passive opponents pass round to you.
const _deal =
    '9C KC 9S KS 9H KH '
    'QC 7D QS QH AC AS '
    'JD QD JC 10C 10S 10H '
    'JS JH AD 10D KD AH '
    '9D 8D';

void main() {
  test('passive opponents pass to the dealer, who picks and buries', () async {
    final text = await play(
      const CliOptionsDto(
        seed: 1,
        opponents: AiKind.passive,
        isPlain: true,
        statedDeal: null,
      ),
      [],
    );
    expect(text, contains('Would you like to pick?'));
    expect(text, isNot(contains('\x1B[')));
  });

  test('a stated deal is dealt exactly, and a whole hand plays out', () async {
    final options = CliOptionsDto(
      seed: 1,
      rounds: 1,
      opponents: AiKind.passive,
      isPlain: true,
      statedDeal: const CardParser().parseAll(_deal),
    );
    final text = await play(options, [
      'y', // pick (passive opponents all passed)
      '1,2', // bury 9♣ K♣
      'n', // no chop
      // Each trick: try every card (illegal ones are just refused), then Enter.
      for (var trick = 0; trick < 6; trick++) ...[
        '1',
        '2',
        '3',
        '4',
        '5',
        '6',
        '',
      ],
    ]);
    expect(text, contains('9♣, K♣, 9♠, K♠, 9♥, K♥'));
    expect(text, contains('Bury 2 cards'));
    expect(text, contains('Hand Result'));
  });

  test('the same seed and input print the same game', () async {
    const options = CliOptionsDto(
      seed: 42,
      opponents: AiKind.rules,
      isPlain: true,
    );
    final lines = ['n', '', '1', '', '1', ''];
    expect(await play(options, lines), await play(options, lines));
  });

  test('a hint is available', () async {
    const options = CliOptionsDto(seed: 3, isPlain: true);
    final text = await play(options, ['?']);
    expect(text, contains('Hint:'));
  });
}

class _NoSeats implements ISeatStore {
  @override
  String? tokenFor(Uri server, String code) => null;

  @override
  void remember(Uri server, String code, String token) {}
}
