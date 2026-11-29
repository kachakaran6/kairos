import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kairos/app/theme/kairos_theme_data.dart';
import 'package:kairos/core/time/clock_provider.dart';
import 'package:kairos/core/time/time_service.dart';
import 'package:kairos/features/timer/presentation/timer_page.dart';

class _MutableClock implements Clock {
  _MutableClock(this.currentUtc);
  DateTime currentUtc;

  @override
  DateTime nowUtc() => currentUtc;
}

void main() {
  Widget wrap(Widget child, {Clock? clock}) {
    return ProviderScope(
      overrides: [
        if (clock != null) clockProvider.overrideWithValue(clock),
      ],
      child: MaterialApp(theme: KairosThemeData.dark(), home: child),
    );
  }

  testWidgets('timer starts, ticks and pauses', (tester) async {
    final clock = _MutableClock(DateTime.utc(2026, 11, 28, 10, 0, 0));
    await tester.pumpWidget(wrap(const TimerPage(initialMinutes: 1), clock: clock));
    await tester.pump();

    expect(find.text('00:01:00'), findsOneWidget);

    await tester.tap(find.text('Start'));
    await tester.pump();
    clock.currentUtc = clock.currentUtc.add(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('00:00:59'), findsOneWidget);

    await tester.tap(find.text('Pause'));
    await tester.pump();
    clock.currentUtc = clock.currentUtc.add(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 2));

    expect(find.text('00:00:59'), findsOneWidget);
  });

  testWidgets('preset switches the remaining time', (tester) async {
    await tester.pumpWidget(wrap(const TimerPage()));

    await tester.tap(find.text('10 min'));
    await tester.pump();

    expect(find.text('00:10:00'), findsOneWidget);
  });
}
