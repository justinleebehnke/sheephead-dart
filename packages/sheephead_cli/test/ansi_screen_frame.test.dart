import 'package:sheephead_cli/sheephead_cli.dart';
import 'package:test/test.dart';

void main() {
  final frame = AnsiScreenFrame();

  test(
    'clears the screen before the content and ends with the hint footer',
    () {
      expect(
        frame.render(content: 'Pick or pass?'),
        '\x1B[2J\x1B[HPick or pass?\n\n(type ? for a hint)\n',
      );
    },
  );

  test('puts an error between content and footer', () {
    expect(
      frame.render(content: 'Pick or pass?', error: 'invalid play'),
      '\x1B[2J\x1B[HPick or pass?\n\ninvalid play\n\n(type ? for a hint)\n',
    );
  });

  test('a note goes into the footer', () {
    expect(
      AnsiScreenFrame(note: 'Table ABCD').render(content: 'Hi'),
      endsWith('Table ABCD · (type ? for a hint)\n'),
    );
  });

  group('PlainScreenFrame', () {
    test('puts a note above the separator', () {
      expect(
        PlainScreenFrame(note: 'Table ABCD').render(content: 'Hi'),
        'Hi\nTable ABCD\n=====\n',
      );
    });

    final plain = PlainScreenFrame();

    test('has no escape codes and ends with the separator', () {
      expect(plain.render(content: 'Hi'), 'Hi\n=====\n');
    });

    test('marks an error', () {
      expect(plain.render(content: 'Hi', error: 'no'), 'Hi\n\n! no\n=====\n');
    });
  });
}
