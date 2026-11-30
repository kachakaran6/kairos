import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kairos/core/widgets/rolling_digit.dart';

void main() {
  testWidgets('old digit leaves and new digit arrives with fixed slot', (tester) async {
    Widget digit(String value) => MaterialApp(home: RollingDigit(digit: value, style: const TextStyle(fontSize: 24)));
    await tester.pumpWidget(digit('3'));
    await tester.pumpAndSettle();
    expect(find.text('3'), findsOneWidget);

    await tester.pumpWidget(digit('4'));
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('3'), findsOneWidget); // old sliding out
    expect(find.text('4'), findsOneWidget); // new sliding in
    await tester.pumpAndSettle();
    expect(find.text('4'), findsOneWidget);

    final slot = tester.getSize(find.byType(SizedBox).first);
    expect(slot.width, greaterThan(0));
  });
}
