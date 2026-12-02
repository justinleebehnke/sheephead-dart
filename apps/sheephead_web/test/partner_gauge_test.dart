@TestOn('vm')
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_web/src/partner_gauge.dart';

void main() {
  testWidgets('the chance of being the partner reads as a gauge, and says it '
      'to a screen reader', (tester) async {
    // When
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: PartnerGauge(percent: 39, onTap: () {})),
      ),
    );

    // Then
    expect(find.bySemanticsLabel('Partner? 39%'), findsOneWidget);
    expect(find.textContaining('%'), findsNothing);
  });

  testWidgets('tapping the gauge asks for the evidence', (tester) async {
    // Given
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: PartnerGauge(percent: 61, onTap: () => taps++)),
      ),
    );

    // When
    await tester.tap(find.byType(PartnerGauge));

    // Then
    expect(taps, 1);
  });

  test('once it is certain, there is nothing left to gauge', () {
    expect(isPartnerUncertain(0), isFalse);
    expect(isPartnerUncertain(100), isFalse);
    expect(isPartnerUncertain(39), isTrue);
  });
}
