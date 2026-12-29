import 'package:flutter_test/flutter_test.dart';
import 'package:tradelink/config/app_config.dart';
import 'package:tradelink/database/local_database_service.dart';
import 'package:tradelink/models/trade_models.dart';
import 'package:tradelink/state/trade_state.dart';

void main() {
  final db = LocalDatabaseService.instance;

  setUp(() async {
    await db.initialize();
  });

  group('LocalDatabaseService backend reliability', () {
    test('updateUserCredentials updates only the target user', () async {
      final alice = UserProfile(
        userId: 'usr-iso-alice',
        fullName: 'Alice Trader',
        email: 'alice.iso@tradelink.test',
        companyName: 'Alice Co',
        phone: '03001112222',
        role: UserRole.agent,
      );
      final bob = UserProfile(
        userId: 'usr-iso-bob',
        fullName: 'Bob Trader',
        email: 'bob.iso@tradelink.test',
        companyName: 'Bob Co',
        phone: '03003334444',
        role: UserRole.importer,
      );

      await db.registerUser(alice, 'AlicePass1!');
      await db.registerUser(bob, 'BobPass1!');

      // Updating Alice to Bob's phone must NOT overwrite Bob's password/name.
      await db.updateUserCredentials(
        userId: 'usr-iso-alice',
        newPhone: '03003334444',
        newPassword: 'AliceNewPass2!',
      );

      final authBob = await db.authenticateUser(
        email: 'bob.iso@tradelink.test',
        password: 'BobPass1!',
      );
      expect(authBob, isNotNull);
      expect(authBob!.fullName, 'Bob Trader');

      final authAlice = await db.authenticateUser(
        email: 'alice.iso@tradelink.test',
        password: 'AliceNewPass2!',
      );
      expect(authAlice, isNotNull);
      expect(authAlice!.phone, '03003334444');
    });

    test('getAllUsers never exposes password fields', () async {
      final users = await db.getAllUsers();
      expect(users, isNotEmpty);
      for (final u in users) {
        expect(u.containsKey('password'), isFalse);
      }
    });

    test('authenticateViaBiometrics returns null for unknown explicit email', () async {
      final user = await db.authenticateViaBiometrics(
        email: 'nonexistent.bio@tradelink.test',
      );
      expect(user, isNull);
    });

    test('deleting all clients does not resurrect seed clients on next read', () async {
      final existing = await db.getAllClients();
      for (final c in existing) {
        await db.deleteClient(c.clientId);
      }
      final afterDelete = await db.getAllClients();
      expect(afterDelete, isEmpty);

      // Restore seeded clients so subsequent tests have normal state.
      await db.seedDefaultClientsIfEmpty();
      final restored = await db.getAllClients();
      expect(restored, isNotEmpty);
    });

    test('AppConfig disables unconfigured placeholder Supabase keys', () {
      expect(AppConfig.supabaseConfigured, isFalse);
    });

    test('TradeState.setHsCatalog ignores empty updates and replaces live codes', () {
      final state = TradeState();
      final originalCount = state.hsCatalog.length;
      state.setHsCatalog([]);
      expect(state.hsCatalog.length, originalCount);

      final custom = HsCodeModel(
        hsCode: '1006.30',
        description: 'Basmati Rice (live)',
        customsDutyPct: 0,
        salesTaxPct: 0,
        additionalDutyPct: 0,
        withholdingTaxPct: 1,
      );
      state.setHsCatalog([custom]);
      expect(state.hsCatalog.single.description, 'Basmati Rice (live)');
    });
  });
}
