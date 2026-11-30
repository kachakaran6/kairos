import 'package:flutter_test/flutter_test.dart';
import 'package:kairos/core/time/clock_ticker.dart';
import 'package:kairos/core/time/time_service.dart';

void main() {
  testWidgets('aligns to real second boundary and corrects drift', (tester) async {
    final clock = FixedClock(DateTime.utc(2026, 11, 29, 12, 34, 56, 999));
    final ticker = KairosClockTicker(clock);
    ticker.start();
    expect(ticker.value, DateTime.utc(2026, 11, 29, 12, 34, 56, 999));
    clock.advance(const Duration(milliseconds: 1));
    await tester.pump(const Duration(milliseconds: 1));
    expect(ticker.value, DateTime.utc(2026, 11, 29, 12, 34, 57));
    clock.advance(const Duration(milliseconds: 999));
    await tester.pump(const Duration(milliseconds: 999));
    clock.advance(const Duration(milliseconds: 1));
    await tester.pump(const Duration(milliseconds: 1));
    expect(ticker.value, DateTime.utc(2026, 11, 29, 12, 34, 58));
    ticker.stop();
    ticker.dispose();
  });
}
