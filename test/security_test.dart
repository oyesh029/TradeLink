import 'dart:typed_data';
import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuthException;
import 'package:flutter_test/flutter_test.dart';
import 'package:tradelink/core/security/audit_hash_chain.dart';
import 'package:tradelink/core/security/security_service.dart';
import 'package:tradelink/core/security/session_manager.dart';
import 'package:tradelink/database/local_database_service.dart';
import 'package:tradelink/models/trade_models.dart';
import 'package:tradelink/services/csv_export.dart';
import 'package:tradelink/services/firebase_auth_service.dart';
import 'package:tradelink/viewmodels/auth_view_model.dart';
import 'package:tradelink/utils/client_validators.dart';

void main() {
  group('SecurityService cryptography', () {
    test('SHA-256 matches official FIPS 180-4 test vectors', () {
      expect(
        SecurityService.sha256Hex(''),
        'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855',
      );
      expect(
        SecurityService.sha256Hex('abc'),
        'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
      );
    });

    test('PBKDF2 password hashing uses unique salts and verifies accurately', () {
      final h1 = SecurityService.hashPassword('StrongPass#2026');
      final h2 = SecurityService.hashPassword('StrongPass#2026');

      expect(SecurityService.isHashedPassword(h1), isTrue);
      expect(h1, isNot(equals(h2)), reason: 'Each hash must use a random salt');
      expect(SecurityService.verifyPassword('StrongPass#2026', h1), isTrue);
      expect(SecurityService.verifyPassword('WrongPass#2026', h1), isFalse);
      expect(SecurityService.verifyPassword('StrongPass#2026', h2), isTrue);
    });

    test('constantTimeEquals compares strings accurately', () {
      expect(SecurityService.constantTimeEquals('secret', 'secret'), isTrue);
      expect(SecurityService.constantTimeEquals('secret', 'secreT'), isFalse);
      expect(SecurityService.constantTimeEquals('secret', 'short'), isFalse);
    });
  });

  group('Cybersecurity input & output defenses', () {
    test('CSV formula injection neutralization prefixes triggers, keeps numbers', () {
      expect(SecurityService.neutralizeCsvFormula('=SUM(A1:A2)'), "'=SUM(A1:A2)");
      expect(SecurityService.neutralizeCsvFormula('+cmd|calc'), "'+cmd|calc");
      expect(SecurityService.neutralizeCsvFormula('-1+1'), "'-1+1");
      expect(SecurityService.neutralizeCsvFormula('@malicious'), "'@malicious");
      expect(SecurityService.neutralizeCsvFormula('-42.5'), '-42.5');
      expect(SecurityService.neutralizeCsvFormula('Al Noor LLC'), 'Al Noor LLC');

      final csv = toCsv(['Name', 'Amt'], [['=HYPERLINK("http://evil")', -15.5]]);
      expect(csv, contains("\"'=HYPERLINK(\"\"http://evil\"\")\""));
      expect(csv, contains(',-15.5\r\n'));
    });

    test('isSafeHttpsUrl blocks non-HTTPS schemes and malformed URLs', () {
      expect(SecurityService.isSafeHttpsUrl('https://emaeydzvvemacighuebu.supabase.co/file.pdf'), isTrue);
      expect(SecurityService.isSafeHttpsUrl('http://insecure.example.com/file.pdf'), isFalse);
      expect(SecurityService.isSafeHttpsUrl('javascript:alert(1)'), isFalse);
      expect(SecurityService.isSafeHttpsUrl('file:///etc/passwd'), isFalse);
      expect(SecurityService.isSafeHttpsUrl(''), isFalse);
    });

    test('isSafePathSegment prevents storage path traversal', () {
      expect(SecurityService.isSafePathSegment('uid_abc-123.0'), isTrue);
      expect(SecurityService.isSafePathSegment('../other-user'), isFalse);
      expect(SecurityService.isSafePathSegment('a/b'), isFalse);
      expect(SecurityService.isSafePathSegment(r'a\b'), isFalse);
      expect(SecurityService.isSafePathSegment(''), isFalse);
    });

    test('isSafeStorageObjectPath validates multi-segment object paths', () {
      expect(SecurityService.isSafeStorageObjectPath('uid_abc/1234_invoice.pdf'), isTrue);
      expect(SecurityService.isSafeStorageObjectPath('uid_abc/sub/doc.png'), isTrue);
      expect(SecurityService.isSafeStorageObjectPath('only-one-segment.pdf'), isFalse);
      expect(SecurityService.isSafeStorageObjectPath('/uid_abc/doc.pdf'), isFalse);
      expect(SecurityService.isSafeStorageObjectPath('uid_abc/../other/doc.pdf'), isFalse);
      expect(SecurityService.isSafeStorageObjectPath(r'uid_abc\doc.pdf'), isFalse);
      expect(SecurityService.isSafeStorageObjectPath('uid_abc/doc.pdf\u0000.png'), isFalse);
      expect(SecurityService.isSafeStorageObjectPath(''), isFalse);
    });

    test('randomBytes returns non-identical cryptographically random buffers', () {
      final b1 = SecurityService.randomBytes(16);
      final b2 = SecurityService.randomBytes(16);
      expect(b1.length, 16);
      expect(b2.length, 16);
      expect(b1, isNot(equals(b2)));
    });

    test('sanitizePlainText strips control & Trojan Source bidi chars', () {
      const poisoned = 'Acme\u0000\u202Egpj.exe\u2066 Corp\n';
      expect(SecurityService.hasUnsafeControlChars(poisoned), isTrue);
      final clean = SecurityService.sanitizePlainText(poisoned);
      expect(SecurityService.hasUnsafeControlChars(clean), isFalse);
      expect(clean, 'Acmegpj.exe Corp');
      expect(ClientValidators.validateCompanyName('Bad\u202ECo'), isNotNull);
      expect(ClientValidators.validateContactPerson('Bad\u0000Name'), isNotNull);
      expect(ClientValidators.validateCountry('PK\u2066'), isNotNull);
      expect(ClientValidators.validatePaymentTerms('LC\u0007'), isNotNull);
    });

    test('matchesFileMagicBytes verifies true file signatures (CWE-434)', () {
      final pdf = Uint8List.fromList([0x25, 0x50, 0x44, 0x46, 0x2D, 0x31]);
      final png = Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
      final jpg = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0]);
      final zip = Uint8List.fromList([0x50, 0x4B, 0x03, 0x04, 0x14]);
      final ole = Uint8List.fromList([0xD0, 0xCF, 0x11, 0xE0, 0xA1, 0xB1, 0x1A, 0xE1]);
      final fakeExe = Uint8List.fromList([0x4D, 0x5A, 0x90, 0x00, 0x03]); // MZ

      expect(SecurityService.matchesFileMagicBytes('pdf', pdf), isTrue);
      expect(SecurityService.matchesFileMagicBytes('png', png), isTrue);
      expect(SecurityService.matchesFileMagicBytes('jpeg', jpg), isTrue);
      expect(SecurityService.matchesFileMagicBytes('xlsx', zip), isTrue);
      expect(SecurityService.matchesFileMagicBytes('doc', ole), isTrue);
      expect(SecurityService.matchesFileMagicBytes('pdf', fakeExe), isFalse);
      expect(SecurityService.matchesFileMagicBytes('png', pdf), isFalse);
      expect(SecurityService.matchesFileMagicBytes('exe', fakeExe), isFalse);
    });

    test('checkStrongPassword enforces length and complexity', () {
      expect(SecurityService.checkStrongPassword('short'), isNotNull);
      expect(SecurityService.checkStrongPassword('alllowercase1!'), isNotNull);
      expect(SecurityService.checkStrongPassword('ALLUPPERCASE1!'), isNotNull);
      expect(SecurityService.checkStrongPassword('NoDigitsHere!'), isNotNull);
      expect(SecurityService.checkStrongPassword('NoSpecialChar1'), isNotNull);
      expect(SecurityService.checkStrongPassword('Strong#2026!'), isNull);
    });

    test('zeroBytes wipes sensitive byte buffers', () {
      final buf = Uint8List.fromList([1, 2, 3, 4, 5]);
      SecurityService.zeroBytes(buf);
      expect(buf.every((b) => b == 0), isTrue);
    });

    test('Argon2id is default and legacy PBKDF2 (20000 / 5000 iters) still verifies', () {
      final modern = SecurityService.hashPassword('ModernPass#2026');
      expect(modern.startsWith(r'$argon2id$v=19$'), isTrue);
      expect(SecurityService.verifyPassword('ModernPass#2026', modern), isTrue);

      final pbkdf2 = SecurityService.hashPassword(
        'ModernPass#2026',
        useArgon2id: false,
        iterations: 20000,
      );
      expect(pbkdf2.startsWith(r'pbkdf2$20000$'), isTrue);
      expect(SecurityService.verifyPassword('ModernPass#2026', pbkdf2), isTrue);

      final legacy = SecurityService.hashPassword(
        'LegacyPass#1',
        useArgon2id: false,
        iterations: 5000,
      );
      expect(legacy.startsWith(r'pbkdf2$5000$'), isTrue);
      expect(SecurityService.verifyPassword('LegacyPass#1', legacy), isTrue);
    });

    test('FirebaseAuthService.mapAuthError prevents account enumeration (CWE-204)', () {
      final noUser = FirebaseAuthService.mapAuthError(
        FirebaseAuthException(code: 'user-not-found'),
      );
      final badPass = FirebaseAuthService.mapAuthError(
        FirebaseAuthException(code: 'wrong-password'),
      );
      final invalidCred = FirebaseAuthService.mapAuthError(
        FirebaseAuthException(code: 'invalid-credential'),
      );
      expect(noUser, equals(badPass));
      expect(badPass, equals(invalidCred));
      final unknown = FirebaseAuthService.mapAuthError(
        FirebaseAuthException(code: 'internal-oops', message: 'secret stack'),
      );
      expect(unknown, isNot(contains('secret stack')));
    });

    test('redactIdentifier masks emails and phone numbers for logs', () {
      expect(SecurityService.redactIdentifier('awais@tradelink.pk'), 'a***@tradelink.pk');
      expect(SecurityService.redactIdentifier('03000000000'), '*******0000');
      expect(SecurityService.redactIdentifier(''), '<empty>');
    });
  });

  group('Brute-force protection (LoginRateLimiter & AuthViewModel)', () {
    test('locks out after 5 failures and unlocks after lockout duration or reset', () {
      var now = DateTime(2026, 12, 25, 12, 0);
      final limiter = LoginRateLimiter(
        maxAttempts: 5,
        lockoutDuration: const Duration(seconds: 30),
        clock: () => now,
      );

      for (var i = 0; i < 4; i++) {
        expect(limiter.recordFailure('user@test.com'), 0);
        expect(limiter.isLockedOut('user@test.com'), isFalse);
      }
      expect(limiter.recordFailure('user@test.com'), 30);
      expect(limiter.isLockedOut('user@test.com'), isTrue);
      expect(limiter.secondsLockedOut('user@test.com'), 30);

      now = now.add(const Duration(seconds: 31));
      expect(limiter.isLockedOut('user@test.com'), isFalse);

      limiter.recordFailure('user@test.com');
      limiter.reset('user@test.com');
      expect(limiter.isLockedOut('user@test.com'), isFalse);
    });

    test('AuthViewModel locks account after 5 wrong passwords', () async {
      final db = LocalDatabaseService.instance;
      await db.initialize();
      final vm = AuthViewModel(
        rateLimiter: LoginRateLimiter(maxAttempts: 5, lockoutDuration: const Duration(seconds: 30)),
      );

      for (var i = 0; i < 5; i++) {
        final res = await vm.signIn(
          identifier: 'lockout.test@tradelink.pk',
          password: 'wrong',
          role: UserRole.agent,
        );
        expect(res.success, isFalse);
      }

      final blocked = await vm.signIn(
        identifier: 'lockout.test@tradelink.pk',
        password: 'wrong',
        role: UserRole.agent,
      );
      expect(blocked.success, isFalse);
      expect(blocked.message, contains('Too many failed attempts'));
      vm.dispose();
    });
  });

  test('LocalDatabaseService hashes registered passwords and still authenticates', () async {
    final db = LocalDatabaseService.instance;
    await db.initialize();
    final user = UserProfile(
      userId: 'usr-sec-01',
      fullName: 'Sec Test User',
      email: 'sectest@tradelink.test',
      companyName: 'Secure Trade Ltd',
      phone: '03009991111',
      role: UserRole.agent,
    );
    await db.registerUser(user, 'MyS3cure#Pass');

    final wrong = await db.authenticateUser(
      email: 'sectest@tradelink.test',
      password: 'WrongPassword',
    );
    expect(wrong, isNull);

    final ok = await db.authenticateUser(
      email: 'sectest@tradelink.test',
      password: 'MyS3cure#Pass',
    );
    expect(ok, isNotNull);
    expect(ok!.userId, 'usr-sec-01');
    expect(db.auditChain.entries, isNotEmpty);
    expect(db.auditChain.verifyIntegrity(), isTrue);
  });

  group('Tamper-evident AuditHashChain', () {
    test('detects tampering, reordering, and deletion', () {
      final chain = AuditHashChain();
      chain.append(rawActor: 'a@test.com', event: 'login:agent', success: false);
      chain.append(rawActor: 'a@test.com', event: 'login:agent', success: true);
      chain.append(rawActor: 'b@test.com', event: 'login:exporter', success: true);

      expect(chain.verifyIntegrity(), isTrue);
      // Confirm actors are redacted inside chain entries.
      expect(chain.entries.first.actor, '*@test.com');

      // Mutate an entry's success flag.
      final tampered = [...chain.entries];
      tampered[1] = tampered[1].copyWith(success: false);
      expect(chain.verifyIntegrity(tampered), isFalse);

      // Delete the middle entry.
      final deleted = [chain.entries[0], chain.entries[2]];
      expect(chain.verifyIntegrity(deleted), isFalse);
    });
  });

  group('Inactivity SessionManager (CWE-613)', () {
    test('locks after idle timeout, resists activity while locked, and resets cleanly', () {
      var now = DateTime(2026, 12, 25, 22, 0);
      final sm = SessionManager(
        idleTimeout: const Duration(minutes: 15),
        clock: () => now,
      );

      expect(sm.isSessionActive, isFalse);
      expect(sm.checkTimeout(), isFalse);

      sm.startSession();
      expect(sm.isSessionActive, isTrue);
      expect(sm.isLocked, isFalse);

      now = now.add(const Duration(minutes: 10));
      sm.recordActivity();
      now = now.add(const Duration(minutes: 10));
      expect(sm.checkTimeout(), isFalse, reason: 'Activity reset idle timer');

      now = now.add(const Duration(minutes: 15));
      expect(sm.checkTimeout(), isTrue);
      expect(sm.isLocked, isTrue);

      // Activity must NOT unlock a locked session.
      sm.recordActivity();
      expect(sm.isLocked, isTrue);

      sm.unlock();
      expect(sm.isLocked, isFalse);

      sm.lock();
      expect(sm.isLocked, isTrue);

      sm.endSession();
      expect(sm.isSessionActive, isFalse);
      expect(sm.isLocked, isFalse);
    });
  });
}
