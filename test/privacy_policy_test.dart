import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradelink/database/local_database_service.dart';
import 'package:tradelink/screens/access/02_account_type_screen.dart';
import 'package:tradelink/screens/access/03_registration_screen.dart';
import 'package:tradelink/screens/insights/privacy_policy_screen.dart';
import 'package:tradelink/state/trade_state.dart';
import 'package:tradelink/theme/app_theme.dart';

Widget _app(Widget home) => TradeStateInherited(
      notifier: TradeState(),
      child: MaterialApp(theme: AppTheme.lightTheme, home: home),
    );

void main() {
  setUp(() async {
    await LocalDatabaseService.instance.initialize();
  });

  testWidgets('Privacy policy lists every section and expands on tap', (tester) async {
    await tester.pumpWidget(_app(const PrivacyPolicyScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Your trade data stays yours'), findsOneWidget);
    expect(find.text('Last updated ${PrivacyPolicyScreen.lastUpdated}'), findsOneWidget);
    expect(find.text('No ads'), findsOneWidget);

    // First section starts open.
    expect(find.textContaining('Account details you enter'), findsOneWidget);

    for (final section in PrivacyPolicyScreen.sections) {
      final title = find.text(section.title);
      await tester.scrollUntilVisible(title, 200, scrollable: find.byType(Scrollable).first);
      expect(title, findsOneWidget);
    }

    // A collapsed section reveals its text when tapped.
    // The loop above ended at the bottom, so scroll back up to it.
    final biometrics = find.text('Biometrics');
    await tester.scrollUntilVisible(biometrics, -200, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    expect(find.textContaining('never receives or stores biometric data'), findsNothing);
    await tester.tap(biometrics);
    await tester.pumpAndSettle();
    expect(find.textContaining('never receives or stores biometric data'), findsOneWidget);

    expect(find.text('Contact'), findsOneWidget);
  });

  testWidgets('Policy opens from onboarding without signing in', (tester) async {
    await tester.pumpWidget(_app(const AccountTypeScreen()));
    await tester.pumpAndSettle();

    final link = find.text('Privacy policy');
    await tester.ensureVisible(link);
    await tester.tap(link);
    await tester.pumpAndSettle();

    expect(find.byType(PrivacyPolicyScreen), findsOneWidget);
    expect(find.text('Your trade data stays yours'), findsOneWidget);
  });

  testWidgets('Registration links to the policy next to the consent box', (tester) async {
    await tester.pumpWidget(_app(const RegistrationScreen()));
    await tester.pumpAndSettle();

    expect(find.text('I have read and agree to the Privacy Policy'), findsOneWidget);
    final link = find.text('Read the privacy policy');
    await tester.ensureVisible(link);
    await tester.tap(link);
    await tester.pumpAndSettle();

    expect(find.byType(PrivacyPolicyScreen), findsOneWidget);
  });
}
