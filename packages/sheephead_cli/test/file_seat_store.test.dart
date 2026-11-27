import 'dart:io';

import 'package:sheephead_cli/sheephead_cli.dart';
import 'package:test/test.dart';

void main() {
  late Directory dir;
  final server = Uri.parse('https://api.sheephead.club');

  setUp(() => dir = Directory.systemTemp.createTempSync('seats'));
  tearDown(() => dir.deleteSync(recursive: true));

  test('remembers a seat token per server and table', () {
    final store = FileSeatStore(File('${dir.path}/nested/seats.json'));
    store.remember(server, 'ABCD', 'secret');

    final again = FileSeatStore(File('${dir.path}/nested/seats.json'));
    expect(again.tokenFor(server, 'ABCD'), 'secret');
    expect(again.tokenFor(server, 'WXYZ'), isNull);
    expect(again.tokenFor(Uri.parse('http://localhost:8080'), 'ABCD'), isNull);
  });

  test('a missing or broken file remembers nothing', () {
    final file = File('${dir.path}/seats.json');
    expect(FileSeatStore(file).tokenFor(server, 'ABCD'), isNull);
    file.writeAsStringSync('{not json');
    expect(FileSeatStore(file).tokenFor(server, 'ABCD'), isNull);
  });
}
