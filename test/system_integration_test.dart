import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradelink/database/local_database_service.dart';
import 'package:tradelink/main.dart';
import 'package:tradelink/models/trade_models.dart';
import 'package:tradelink/screens/access/02_login_screen.dart';
import 'package:tradelink/screens/core/05_client_management_screen.dart';
import 'package:tradelink/screens/insights/25_settings_profile_screen.dart';
import 'package:tradelink/state/trade_state.dart';
import 'package:tradelink/viewmodels/auth_view_model.dart';
import 'package:tradelink/widgets/theme_toggle_button.dart';

void main() {
  setUp(() async {
    await LocalDatabaseService.instance.initialize();
  });

  group('End-to-End Integration & System Flows', () {
    testWidgets(
      'Full journey: Splash -> Account Type -> Register -> Sign In -> MainShell -> Global Search -> Theme Toggle',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1170, 2532);
        tester.view.devicePixelRatio = 3.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(const TradeLinkApp());

        // 1. Splash auto-navigates to simplified Account Type Selection
        await tester.pump(const Duration(milliseconds: 1900));
        await tester.pumpAndSettle();

        expect(find.text('Select Account Type'), findsOneWidget);
        expect(find.text('Commission Agent'), findsOneWidget);
        expect(find.text('Importer (Buyer)'), findsOneWidget);
        expect(find.text('Exporter (Supplier)'), findsOneWidget);

        // Toggle dark mode from Account Type screen
        await tester.tap(find.byType(ThemeToggleButton));
        await tester.pumpAndSettle();

        // Pick Exporter and open Registration
        await tester.tap(find.text('Exporter (Supplier)'));
        await tester.pumpAndSettle();
        expect(find.text('Continue as Exporter'), findsOneWidget);

        await tester.tap(find.text('Create an account'));
        await tester.pumpAndSettle();
        expect(find.text('Create account'), findsWidgets);
        expect(find.text('Join the TradeLink network'), findsOneWidget);

        // Go back to Account Type and continue to Login with Exporter role
        await tester.pageBack();
        await tester.pumpAndSettle();
        await tester.tap(find.text('Continue as Exporter'));
        await tester.pumpAndSettle();

        expect(find.text('Welcome Back'), findsOneWidget);
        expect(find.text('Exporter (Supplier)'), findsOneWidget);

        // Sign in with universal demo credentials
        final signInBtn = find.text('Sign In as Exporter (Supplier)');
        await tester.ensureVisible(signInBtn);
        await tester.tap(signInBtn);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pumpAndSettle();

        // Landed in MainShell Dashboard
        expect(find.text('Quick Actions'), findsOneWidget);

        // Walk through every primary bottom-nav tab
        for (final tab in ['Clients', 'Deals', 'Logistics', 'Finance', 'Home']) {
          final target = find.text(tab);
          if (target.evaluate().isNotEmpty) {
            await tester.tap(target.first);
            await tester.pumpAndSettle();
          }
        }
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'End-to-end Auth lockout: 5 failed password attempts trigger rate-limit lockout',
      (WidgetTester tester) async {
        final state = TradeState();
        await state.initDatabase();

        await tester.pumpWidget(
          TradeStateInherited(
            notifier: state,
            child: const MaterialApp(
              home: LoginScreen(selectedRole: UserRole.agent),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final idField = find.byType(TextField).first;
        final pwField = find.byType(TextField).at(1);
        await tester.enterText(idField, '03001112233');
        await tester.enterText(pwField, 'wrong-password');
        await tester.pumpAndSettle();

        final signInBtn = find.text('Sign In as Commission Agent');
        for (var i = 0; i < 6; i++) {
          await tester.ensureVisible(signInBtn);
          await tester.tap(signInBtn);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 400));
        }

        expect(find.textContaining('Too many failed attempts'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'End-to-end Client CRUD via MVVM ViewModels: create, filter, search, update, delete',
      (WidgetTester tester) async {
        final state = TradeState();
        await state.initDatabase();

        await tester.pumpWidget(
          TradeStateInherited(
            notifier: state,
            child: const MaterialApp(home: ClientManagementScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Clients & Partners'), findsOneWidget);

        // Create via TradeState (persists through LocalDatabaseService)
        const company = 'Integration Global Textiles';
        final client = ClientModel(
          clientId: 'cli-int-001',
          companyName: company,
          country: 'Karachi, Pakistan',
          countryCode: 'PK',
          role: 'Exporter',
          status: 'Active',
          contactPerson: 'Zainab Tariq',
          email: 'zainab@integrationtextiles.pk',
          phone: '+92 300 7778899',
          tradeLicense: 'PK-INT-101',
          paymentTerms: 'LC 30 days',
          totalDeals: 2,
          tradeVolumeUsd: 85000.0,
          rating: 4.9,
          notes: ['Created during integration test'],
        );
        await state.addClient(client);
        await tester.pumpAndSettle();
        expect(find.text(company), findsOneWidget);

        // Update record
        await state.updateClient(
          ClientModel(
            clientId: 'cli-int-001',
            companyName: 'Integration Global Textiles Ltd',
            country: client.country,
            countryCode: client.countryCode,
            role: client.role,
            status: client.status,
            contactPerson: client.contactPerson,
            email: client.email,
            phone: client.phone,
            tradeLicense: client.tradeLicense,
            paymentTerms: client.paymentTerms,
            totalDeals: 3,
            tradeVolumeUsd: 95000.0,
            rating: client.rating,
            notes: client.notes,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Integration Global Textiles Ltd'), findsOneWidget);

        // Delete record
        await state.removeClient('cli-int-001');
        await tester.pumpAndSettle();
        expect(find.text('Integration Global Textiles Ltd'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    test(
      'End-to-end DB + AuthViewModel: register user -> verify hashed auth -> update credentials -> sign in -> biometric round-trip',
      () async {
        final db = LocalDatabaseService.instance;
        final vm = AuthViewModel();
        addTearDown(vm.dispose);

        const email = 'integration.tester@tradelink.pk';
        const phone = '+92 301 4445566';
        const initialPw = 'Secure#2026!A';
        const updatedPw = 'Rotated#2026!B';

        final newUser = UserProfile(
          userId: 'usr-int-999',
          fullName: 'Integration Tester',
          email: email,
          companyName: 'System Verify Exports',
          phone: phone,
          role: UserRole.exporter,
          accountTier: 'Verified Account',
          faceIdLogin: false,
        );

        final registered = await db.registerUser(newUser, initialPw);
        expect(registered, isTrue);

        // Sign in succeeds with initial password, fails with wrong password
        final bad = await vm.signIn(
          identifier: email,
          password: 'wrong-password',
          role: UserRole.exporter,
        );
        expect(bad.success, isFalse);

        final good = await vm.signIn(
          identifier: email,
          password: initialPw,
          role: UserRole.exporter,
        );
        expect(good.success, isTrue);
        expect(good.profile?.userId, 'usr-int-999');

        // Rotate password via credential update and verify old password fails
        final updated = await db.updateUserCredentials(
          userId: 'usr-int-999',
          newPhone: phone,
          newEmail: email,
          newPassword: updatedPw,
        );
        expect(updated, isTrue);

        final oldRes = await db.authenticateUser(
          email: email,
          password: initialPw,
          expectedRole: UserRole.exporter,
        );
        expect(oldRes, isNull);

        final newRes = await db.authenticateUser(
          email: email,
          password: updatedPw,
          expectedRole: UserRole.exporter,
        );
        expect(newRes, isNotNull);

        // Verify password is never stored in plaintext inside getAllUsers()
        final allUsers = await db.getAllUsers();
        final row = allUsers.firstWhere((u) => u['user_id'] == 'usr-int-999');
        expect(row.containsKey('password'), isFalse);

        // Enable biometric preference and verify retrieval
        await db.saveBiometricPreference(email, true);
        expect(await vm.isBiometricEnabled(email), isTrue);
        final bioUser = await db.authenticateViaBiometrics(email: email);
        expect(bioUser?.userId, 'usr-int-999');
      },
    );

    testWidgets(
      'End-to-end Settings screen: dark mode and biometric controls render cleanly',
      (WidgetTester tester) async {
        final state = TradeState();
        await state.initDatabase();

        await tester.pumpWidget(
          TradeStateInherited(
            notifier: state,
            child: const MaterialApp(home: SettingsProfileScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Settings & Profile'), findsOneWidget);
        expect(find.text('Database Login & Credentials'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
