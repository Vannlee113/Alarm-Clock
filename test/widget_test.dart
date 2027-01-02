import 'package:flutter_test/flutter_test.dart';
import 'package:alarm_clock/main.dart';

void main() {
  testWidgets('alarm clock opens Settings with sound controls', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const AlarmClockApp());

    expect(find.text('DAYBREAK'), findsOneWidget);
    expect(find.text('Your alarms'), findsOneWidget);

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();

    expect(find.text('Default alarm sound'), findsOneWidget);
    expect(find.text('Add sound'), findsOneWidget);
    expect(find.text('Test default alarm sound'), findsOneWidget);
  });
}
