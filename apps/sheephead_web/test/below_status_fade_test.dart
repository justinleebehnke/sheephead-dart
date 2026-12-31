import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_web/src/below_status_fade.dart';

Future<double> _titleTop(WidgetTester tester, {required bool isFaded}) async {
  await tester.pumpWidget(
    MaterialApp(
      builder: (_, child) => BelowStatusFade(isFaded: isFaded, child: child!),
      home: Scaffold(appBar: AppBar(title: const Text('Sheephead'))),
    ),
  );
  return tester.getTopLeft(find.text('Sheephead')).dy;
}

void main() {
  testWidgets('where the phone fades the top of the app, the title starts '
      'below the fade', (tester) async {
    final usual = await _titleTop(tester, isFaded: false);
    final lowered = await _titleTop(tester, isFaded: true);
    expect(lowered - usual, BelowStatusFade.depth);
  });

  testWidgets('screens without a title bar keep clear of it too', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        builder: (_, child) => BelowStatusFade(isFaded: true, child: child!),
        home: const SafeArea(
          child: Align(alignment: Alignment.topLeft, child: Text('hand')),
        ),
      ),
    );
    expect(tester.getTopLeft(find.text('hand')).dy, BelowStatusFade.depth);
  });
}
