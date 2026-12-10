import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focusly/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({
        // 1-minute focus so the test can finish a session quickly.
        'focusly.settings': '{"focus":1,"short":1,"long":5}',
      }));

  void tallScreen(WidgetTester tester) {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
  }

  testWidgets('start, pause, reset and skip a focus session',
      (tester) async {
    tallScreen(tester);
    await tester.pumpWidget(const FocuslyApp(skipSplash: true));
    await tester.pumpAndSettle();
    expect(find.text('01:00'), findsOneWidget);

    await tester.tap(find.byKey(const Key('playPause')));
    await tester.pump(const Duration(seconds: 2));
    expect(find.byTooltip('Pause'), findsOneWidget);

    await tester.tap(find.byKey(const Key('playPause')));
    await tester.pump();
    await tester.tap(find.byTooltip('Reset'));
    await tester.pump();
    expect(find.text('01:00'), findsOneWidget);

    // Skipping moves to a break without recording a session.
    await tester.tap(find.byTooltip('Skip'));
    await tester.pumpAndSettle();
    expect(find.text('SHORT BREAK'), findsOneWidget);
    expect((await Store.sessions()), isEmpty);
  });

  testWidgets('stats page shows empty state', (tester) async {
    tallScreen(tester);
    await tester.pumpWidget(const FocuslyApp(skipSplash: true));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Stats'));
    await tester.pumpAndSettle();
    expect(find.text('No sessions yet'), findsOneWidget);
  });
}
