// Audit: opens every module and screen, taps every control (and every
// control in the dialog, sheet or page it opens) on two phone sizes and in
// dark mode, and records any exception. Slow (~10 min), so it runs on demand:
//   flutter test --run-skipped -t audit test/module_audit_test.dart
@Tags(['audit'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradelink/database/local_database_service.dart';
import 'package:tradelink/screens/access/02_account_type_screen.dart';
import 'package:tradelink/screens/access/02_login_screen.dart';
import 'package:tradelink/screens/access/03_registration_screen.dart';
import 'package:tradelink/screens/core/04_dashboard_screen.dart';
import 'package:tradelink/screens/core/06_client_profile_screen.dart';
import 'package:tradelink/screens/deal_cycle/13_order_details_screen.dart';
import 'package:tradelink/screens/insights/backend_ops_screen.dart';
import 'package:tradelink/screens/insights/global_search_screen.dart';
import 'package:tradelink/screens/insights/privacy_policy_screen.dart';
import 'package:tradelink/screens/insights/storage_inspector_screen.dart';
import 'package:tradelink/screens/shell/main_shell.dart';
import 'package:tradelink/screens/shell/modules_directory_sheet.dart';
import 'package:tradelink/state/trade_state.dart';
import 'package:tradelink/theme/app_theme.dart';

Widget _host(TradeModule m, {bool dark = false}) => TradeStateInherited(
      key: UniqueKey(),
      notifier: TradeState(),
      child: MaterialApp(
        theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(onPressed: () => m.open(context), child: const Text('OPEN_MODULE')),
            ),
          ),
        ),
      ),
    );

bool _isControl(Widget w) =>
    (w is IconButton && w.onPressed != null && w.tooltip != 'Back') ||
    (w is FloatingActionButton && w.onPressed != null) ||
    (w is ButtonStyleButton && w.onPressed != null) ||
    (w is Switch && w.onChanged != null) ||
    (w is Checkbox && w.onChanged != null) ||
    (w is ListTile && w.onTap != null) ||
    (w is InkWell && w.onTap != null) ||
    (w is GestureDetector && w.onTap != null);

String _describe(WidgetTester tester, Element e) {
  final texts = <String>[];
  void visit(Element el) {
    final w = el.widget;
    if (w is Text && w.data != null) texts.add(w.data!);
    if (w is Tooltip && w.message != null) texts.add('tip:${w.message}');
    if (w is Icon && w.icon != null) texts.add('icon:${w.icon!.codePoint.toRadixString(16)}');
    if (texts.length < 3) el.visitChildren(visit);
  }
  visit(e);
  return '${e.widget.runtimeType}(${texts.take(3).join(" | ")})';
}

Future<void> _openModule(WidgetTester tester, TradeModule m, {bool dark = false}) async {
  await tester.pumpWidget(_host(m, dark: dark));
  await tester.tap(find.text('OPEN_MODULE'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
}

/// Screens outside the module registry.
final _otherScreens = [
  TradeModule('Other', 'Main shell', Icons.home, (_) => const MainShell()),
  TradeModule('Other', 'Dashboard', Icons.home, (_) => const DashboardScreen()),
  TradeModule('Other', 'Modules directory', Icons.apps, (_) => const ModulesDirectoryScreen()),
  TradeModule('Other', 'Finance hub', Icons.wallet, (_) => const FinanceHubScreen()),
  TradeModule('Other', 'Client profile', Icons.person,
      (c) => ClientProfileScreen(client: TradeStateInherited.of(c).clients.first)),
  TradeModule('Other', 'Order details', Icons.receipt,
      (c) => OrderDetailsScreen(order: TradeStateInherited.of(c).orders.first)),
  TradeModule('Other', 'Account type', Icons.person, (_) => const AccountTypeScreen()),
  TradeModule('Other', 'Login', Icons.login, (_) => const LoginScreen()),
  TradeModule('Other', 'Registration', Icons.app_registration, (_) => const RegistrationScreen()),
  TradeModule('Other', 'Privacy policy', Icons.privacy_tip, (_) => const PrivacyPolicyScreen()),
  TradeModule('Other', 'Search', Icons.search, (_) => const GlobalSearchScreen()),
  TradeModule('Other', 'Server console', Icons.monitor_heart_outlined, (_) => const BackendOpsScreen()),
  TradeModule('Other', 'Storage inspector', Icons.storage_rounded, (_) => const StorageInspectorScreen()),
];

void main() {
  setUp(() async {
    await LocalDatabaseService.instance.initialize();
  });

  final problems = <String>[];

  const configs = [(Size(1170, 2532), 3.0, false, '390x844'), (Size(1080, 2220), 3.0, true, '360x740 dark')];
  for (final (size, dpr, dark, name) in configs) {
  for (final m in [...kTradeModules, ..._otherScreens]) {
    testWidgets('audit ${m.title} $name', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = dpr;
      addTearDown(tester.view.reset);

      await _openModule(tester, m, dark: dark);
      final err = tester.takeException();
      if (err != null) problems.add('${m.title} $name: OPEN -> $err');

      final controls = find.byWidgetPredicate(_isControl, skipOffstage: true).hitTestable();
      final count = controls.evaluate().length;
      for (var i = 0; i < count && i < 40; i++) {
        await _openModule(tester, m, dark: dark);
        final now = find.byWidgetPredicate(_isControl, skipOffstage: true).hitTestable();
        final els = now.evaluate().toList();
        if (i >= els.length) break;
        final label = _describe(tester, els[i]);
        final before = els.map((e) => e.widget).toSet();
        try {
          await tester.tap(now.at(i), warnIfMissed: false);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 400));
          await tester.pump(const Duration(seconds: 5));
        } catch (e) {
          problems.add('${m.title} $name: tap $label -> $e');
        }
        final ex = tester.takeException();
        if (ex != null) problems.add('${m.title} $name: tap $label -> $ex');

        // Level 2: controls that appeared (dialog, sheet, form, detail page).
        final fresh = find
            .byWidgetPredicate((w) => _isControl(w) && !before.contains(w), skipOffstage: true)
            .hitTestable()
            .evaluate()
            .toList();
        for (var j = 0; j < fresh.length && j < 15; j++) {
          final el = fresh[j];
          if (!el.mounted) continue;
          final target = find.byElementPredicate((e) => identical(e, el));
          // An earlier tap may have closed the dialog or page: nothing to tap.
          if (target.evaluate().isEmpty) continue;
          final sub = _describe(tester, el);
          try {
            await tester.tap(target, warnIfMissed: false);
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 400));
            await tester.pump(const Duration(seconds: 5));
          } catch (e) {
            problems.add('${m.title} $name: $label > $sub -> $e');
          }
          final ex2 = tester.takeException();
          if (ex2 != null) problems.add('${m.title} $name: $label > $sub -> $ex2');
        }
      }
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 6));
    });
  }
  }

  tearDownAll(() {
    // ignore: avoid_print
    print('AUDIT REPORT (${problems.length} problems)\n${problems.join('\n')}');
    expect(problems, isEmpty, reason: 'Controls that threw while tapped');
  });
}
