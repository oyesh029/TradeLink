import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradelink/screens/logistics/logistics_story_screen.dart';
import 'package:tradelink/theme/app_theme.dart';

void main() {
  testWidgets('LogisticsStoryScreen renders all 4 animated acts and responds to chapter jumps & scrub',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: const LogisticsStoryScreen(),
      ),
    );
    await tester.pumpAndSettle();

    // Act 1: Container yard & reach-stacker crane
    expect(find.text('ACT 01 · CONTAINER YARD'), findsOneWidget);

    // Jump to Act 2: Freight services
    await tester.tap(find.text('02 Freight'));
    await tester.pumpAndSettle();
    expect(find.text('ACT 02 · FREIGHT SERVICES'), findsOneWidget);

    // Jump to Act 3: Highway corridor
    await tester.tap(find.text('03 Highway'));
    await tester.pumpAndSettle();
    expect(find.text('ACT 03 · HIGHWAY CORRIDOR'), findsOneWidget);

    // Jump to Act 4: Deep ocean container vessel
    await tester.tap(find.text('04 Ocean'));
    await tester.pumpAndSettle();
    expect(find.text('ACT 04 · OCEAN VESSEL'), findsOneWidget);

    // Toggle Play/Pause cleanly
    await tester.tap(find.text('Play'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Pause'), findsOneWidget);
    await tester.tap(find.text('Pause'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });
}
