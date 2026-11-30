import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kairos/core/widgets/widget_suite/kairos_widget_canvas.dart';
import 'package:kairos/core/widgets/widget_suite/widget_config.dart';
import 'package:kairos/core/widgets/widget_suite/widget_data_snapshot.dart';

void main() {
  final nowUtc = DateTime.utc(2026, 11, 29, 12, 34, 56);
  final data = KairosWidgetDataSnapshot(
    generatedAtUtc: nowUtc,
    isDark: true,
    accentColorHex: '#E8895A',
    use24HourFormat: true,
    showSeconds: false,
    firstDayMonday: true,
    nextMoments: const <Map<String, dynamic>>[],
    pastMoments: const <Map<String, dynamic>>[],
    worldClockCities: const <Map<String, dynamic>>[],
  );

  testWidgets('uses real date, not hard-coded sample date', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: KairosWidgetCanvas(
          spec: const WidgetSpec(showDayName: true, showMonth: true, showYear: true),
          data: data,
          size: const Size(304, 152),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Sun'), findsWidgets);
    expect(find.textContaining('29'), findsWidgets);
    expect(find.textContaining('Nov'), findsWidgets);
    expect(find.textContaining('TUE, 17 NOV'), findsNothing);
    expect(find.textContaining('TUE'), findsNothing);
  });

  testWidgets('background opacity really changes alpha', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: KairosWidgetCanvas(
          spec: const WidgetSpec(backgroundOpacity: 0.0, backgroundType: 'solid', backgroundColor: '#FF0000'),
          data: data,
          size: const Size(304, 152),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final box = tester.widget<DecoratedBox>(find.byType(DecoratedBox).first).decoration as BoxDecoration;
    expect(box.color?.a, 0.0);
  });
}
