import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'argon2id.dart';

/// Core cybersecurity & information security primitives for TradeLink.
///
/// Implemented in pure Dart with zero external dependencies so it works
/// uniformly across Android, iOS, Web, and Desktop (and inside offline tests):
/// * FIPS 180-4 SHA-256 + RFC 2104 HMAC-SHA256
/// * Salted PBKDF2-HMAC-SHA256 password hashing (CWE-256 / OWASP M9)
/// * Constant-time string comparison to prevent timing attacks (CWE-208)
/// * Progressive brute-force login rate limiting (CWE-307)
/// * CSV formula injection neutralization (CWE-1236)
/// * Storage path traversal & safe HTTPS URL validation (CWE-22 / CWE-601)
/// * Sensitive data redaction helper for logs (CWE-532)
class SecurityService {
  SecurityService._();

  static const int _defaultPbkdf2Iterations = 20000;
  static const int _saltLengthBytes = 16;
  static const int _derivedKeyBytes = 32;
  static const String _hashPrefix = 'pbkdf2';

  static final Random _secureRandom = Random.secure();

  /// Generates cryptographically secure random bytes (CWE-338: never falls
  /// back to a predictable non-cryptographic PRNG).
  static Uint8List randomBytes(int length) {
    final out = Uint8List(length);
    for (var i = 0; i < length; i++) {
      out[i] = _secureRandom.nextInt(256);
    }
    return out;
  }

  /// Computes a SHA-256 digest (FIPS 180-4) over [data].
  static Uint8List sha256Bytes(List<int> data) {
    const k = <int>[
      0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1,
      0x923f82a4, 0xab1c5ed5, 0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3,
      0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174, 0xe49b69c1, 0xefbe4786,
      0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
      0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147,
      0x06ca6351, 0x14292967, 0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13,
      0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85, 0xa2bfe8a1, 0xa81a664b,
      0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
      0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a,
      0x5b9cca4f, 0x682e6ff3, 0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208,
      0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
    ];

    int rotr(int x, int n) => ((x >> n) | (x << (32 - n))) & 0xFFFFFFFF;

    final bitLen = data.length * 8;
    final padLen = ((56 - ((data.length + 1) % 64)) + 64) % 64;
    final padded = Uint8List(data.length + 1 + padLen + 8);
    padded.setRange(0, data.length, data);
    padded[data.length] = 0x80;
    final bd = ByteData.sublistView(padded);
    // Write 64-bit big-endian bit length safely across JS/VM.
    bd.setUint32(padded.length - 8, (bitLen ~/ 0x100000000) & 0xFFFFFFFF, Endian.big);
    bd.setUint32(padded.length - 4, bitLen & 0xFFFFFFFF, Endian.big);

    var h0 = 0x6a09e667;
    var h1 = 0xbb67ae85;
    var h2 = 0x3c6ef372;
    var h3 = 0xa54ff53a;
    var h4 = 0x510e527f;
    var h5 = 0x9b05688c;
    var h6 = 0x1f83d9ab;
    var h7 = 0x5be0cd19;

    final w = Uint32List(64);
    for (var offset = 0; offset < padded.length; offset += 64) {
      for (var i = 0; i < 16; i++) {
        w[i] = bd.getUint32(offset + i * 4, Endian.big);
      }
      for (var i = 16; i < 64; i++) {
        final s0 = rotr(w[i - 15], 7) ^ rotr(w[i - 15], 18) ^ (w[i - 15] >> 3);
        final s1 = rotr(w[i - 2], 17) ^ rotr(w[i - 2], 19) ^ (w[i - 2] >> 10);
        w[i] = (w[i - 16] + s0 + w[i - 7] + s1) & 0xFFFFFFFF;
      }

      var a = h0, b = h1, c = h2, d = h3, e = h4, f = h5, g = h6, h = h7;
      for (var i = 0; i < 64; i++) {
        final s1 = rotr(e, 6) ^ rotr(e, 11) ^ rotr(e, 25);
        final ch = (e & f) ^ ((~e & 0xFFFFFFFF) & g);
        final temp1 = (h + s1 + ch + k[i] + w[i]) & 0xFFFFFFFF;
        final s0 = rotr(a, 2) ^ rotr(a, 13) ^ rotr(a, 22);
        final maj = (a & b) ^ (a & c) ^ (b & c);
        final temp2 = (s0 + maj) & 0xFFFFFFFF;

        h = g;
        g = f;
        f = e;
        e = (d + temp1) & 0xFFFFFFFF;
        d = c;
        c = b;
        b = a;
        a = (temp1 + temp2) & 0xFFFFFFFF;
      }

      h0 = (h0 + a) & 0xFFFFFFFF;
      h1 = (h1 + b) & 0xFFFFFFFF;
      h2 = (h2 + c) & 0xFFFFFFFF;
      h3 = (h3 + d) & 0xFFFFFFFF;
      h4 = (h4 + e) & 0xFFFFFFFF;
      h5 = (h5 + f) & 0xFFFFFFFF;
      h6 = (h6 + g) & 0xFFFFFFFF;
      h7 = (h7 + h) & 0xFFFFFFFF;
    }

    final out = Uint8List(32);
    final outBd = ByteData.sublistView(out);
    outBd.setUint32(0, h0, Endian.big);
    outBd.setUint32(4, h1, Endian.big);
    outBd.setUint32(8, h2, Endian.big);
    outBd.setUint32(12, h3, Endian.big);
    outBd.setUint32(16, h4, Endian.big);
    outBd.setUint32(20, h5, Endian.big);
    outBd.setUint32(24, h6, Endian.big);
    outBd.setUint32(28, h7, Endian.big);
    return out;
  }

  /// Lowercase hex SHA-256 digest of a UTF-8 string.
  static String sha256Hex(String input) {
    final digest = sha256Bytes(utf8.encode(input));
    final sb = StringBuffer();
    for (final b in digest) {
      sb.write(b.toRadixString(16).padLeft(2, '0'));
    }
    return sb.toString();
  }

  /// Computes HMAC-SHA256 (RFC 2104).
  static Uint8List hmacSha256(List<int> key, List<int> message) {
    const blockSize = 64;
    final k = key.length > blockSize ? sha256Bytes(key) : key;
    final paddedKey = Uint8List(blockSize)..setRange(0, k.length, k);

    final inner = Uint8List(blockSize + message.length);
    final outer = Uint8List(blockSize + 32);
    for (var i = 0; i < blockSize; i++) {
      inner[i] = paddedKey[i] ^ 0x36;
      outer[i] = paddedKey[i] ^ 0x5c;
    }
    inner.setRange(blockSize, inner.length, message);
    final innerHash = sha256Bytes(inner);
    outer.setRange(blockSize, outer.length, innerHash);
    return sha256Bytes(outer);
  }

  /// Derives a 32-byte key using PBKDF2-HMAC-SHA256 (RFC 2898 / single block).
  static Uint8List _pbkdf2Sha256(
    List<int> password,
    List<int> salt,
    int iterations,
  ) {
    final saltWithIndex = Uint8List(salt.length + 4)
      ..setRange(0, salt.length, salt);
    saltWithIndex[salt.length + 3] = 1;

    var u = hmacSha256(password, saltWithIndex);
    final result = Uint8List.fromList(u);
    for (var i = 1; i < iterations; i++) {
      u = hmacSha256(password, u);
      for (var j = 0; j < _derivedKeyBytes; j++) {
        result[j] ^= u[j];
      }
    }
    return result;
  }

  /// Returns true when [stored] is already hashed (Argon2id PHC or legacy PBKDF2).
  static bool isHashedPassword(String stored) {
    if (Argon2id.isArgon2idHash(stored)) return true;
    final parts = stored.split(r'$');
    return parts.length == 4 && parts[0] == _hashPrefix;
  }

  /// Hashes a plaintext password using salted **Argon2id** (RFC 9106 PHC format).
  ///
  /// Pass [useArgon2id] = `false` only when explicitly generating legacy PBKDF2
  /// vectors for backward-compatibility tests.
  static String hashPassword(
    String password, {
    Uint8List? salt,
    int iterations = 2,
    int memoryKiB = 1024,
    int parallelism = 1,
    bool useArgon2id = true,
  }) {
    final useSalt = salt ?? randomBytes(_saltLengthBytes);
    if (useArgon2id) {
      return Argon2id.hash(
        password,
        salt: useSalt,
        memoryKiB: memoryKiB,
        iterations: iterations,
        parallelism: parallelism,
      );
    }
    final pbkdf2Iters = iterations < 100 ? _defaultPbkdf2Iterations : iterations;
    final dk = _pbkdf2Sha256(utf8.encode(password), useSalt, pbkdf2Iters);
    return '$_hashPrefix\$$pbkdf2Iters\$${base64Url.encode(useSalt)}\$${base64Url.encode(dk)}';
  }

  /// Verifies [candidate] against [stored] using constant-time comparison.
  /// Supports Argon2id PHC hashes, legacy PBKDF2 hashes, and legacy plaintext
  /// values so callers can transparently migrate them on login.
  static bool verifyPassword(String candidate, String stored) {
    if (Argon2id.isArgon2idHash(stored)) {
      return Argon2id.verify(candidate, stored);
    }
    if (!isHashedPassword(stored)) {
      return constantTimeEquals(candidate, stored);
    }
    final parts = stored.split(r'$');
    final iterations = int.tryParse(parts[1]);
    if (iterations == null || iterations <= 0 || iterations > 500000) {
      return false;
    }
    try {
      final salt = base64Url.decode(parts[2]);
      final expectedHash = parts[3];
      final actualBytes = _pbkdf2Sha256(utf8.encode(candidate), salt, iterations);
      return constantTimeEquals(base64Url.encode(actualBytes), expectedHash);
    } catch (_) {
      return false;
    }
  }

  /// Constant-time equality comparison to mitigate timing attacks (CWE-208).
  static bool constantTimeEquals(String a, String b) {
    final aBytes = utf8.encode(a);
    final bBytes = utf8.encode(b);
    var diff = aBytes.length ^ bBytes.length;
    final len = max(aBytes.length, bBytes.length);
    for (var i = 0; i < len; i++) {
      final av = i < aBytes.length ? aBytes[i] : 0;
      final bv = i < bBytes.length ? bBytes[i] : 0;
      diff |= av ^ bv;
    }
    return diff == 0;
  }

  /// Neutralizes spreadsheet formula injection (CWE-1236) in exported CSV cells.
  /// Pure numeric values (e.g. `-42.5`) are left unchanged.
  static String neutralizeCsvFormula(String cellText) {
    if (cellText.isEmpty) return cellText;
    final first = cellText[0];
    const formulaPrefixes = {'=', '+', '-', '@', '\t', '\r'};
    if (!formulaPrefixes.contains(first)) return cellText;
    if ((first == '-' || first == '+') && double.tryParse(cellText.trim()) != null) {
      return cellText;
    }
    return "'$cellText";
  }

  /// Validates that an external URL uses HTTPS and has a non-empty host (CWE-601).
  static bool isSafeHttpsUrl(String url) {
    final uri = Uri.tryParse(url.trim());
    return uri != null && uri.scheme.toLowerCase() == 'https' && uri.host.isNotEmpty;
  }

  /// Validates a single cloud storage path segment (no traversal or slashes).
  static bool isSafePathSegment(String segment) {
    if (segment.isEmpty || segment.length > 128) return false;
    if (segment.contains('/') || segment.contains('\\') || segment.contains('..')) {
      return false;
    }
    return RegExp(r'^[A-Za-z0-9._-]+$').hasMatch(segment);
  }

  /// Validates a relative multi-segment storage object path (`{uid}/{file}`).
  static bool isSafeStorageObjectPath(String path) {
    final trimmed = path.trim();
    if (trimmed.isEmpty || trimmed.length > 512) return false;
    if (trimmed.startsWith('/') || trimmed.contains('\\') || trimmed.contains('\u0000')) {
      return false;
    }
    final segments = trimmed.split('/');
    if (segments.length < 2) return false;
    return segments.every(isSafePathSegment);
  }

  /// Zeroes a mutable byte buffer after sensitive use (best-effort hygiene).
  static void zeroBytes(Uint8List buffer) {
    buffer.fillRange(0, buffer.length, 0);
  }

  /// Strips ASCII control characters, null bytes, and Unicode bidirectional
  /// override/isolate spoofing characters (Trojan Source / CWE-116).
  static String sanitizePlainText(String input, {int maxLength = 200}) {
    final cleaned = input
        .replaceAll(RegExp(r'[\u0000-\u0008\u000B\u000C\u000E-\u001F\u007F]'), '')
        .replaceAll(RegExp(r'[\u200E\u200F\u202A-\u202E\u2066-\u2069]'), '')
        .trim();
    return cleaned.length > maxLength ? cleaned.substring(0, maxLength) : cleaned;
  }

  /// Checks whether [input] contains control or bidi-spoofing characters.
  static bool hasUnsafeControlChars(String input) =>
      RegExp(r'[\u0000-\u0008\u000B\u000C\u000E-\u001F\u007F\u200E\u200F\u202A-\u202E\u2066-\u2069]')
          .hasMatch(input);

  /// Verifies real file header magic bytes match the declared extension (CWE-434).
  /// Prevents disguised executables/HTML/SVG files renamed to `.pdf` or `.png`.
  static bool matchesFileMagicBytes(String extension, Uint8List bytes) {
    if (bytes.length < 4) return false;
    final ext = extension.trim().toLowerCase().replaceFirst(RegExp(r'^\.'), '');
    switch (ext) {
      case 'pdf':
        // `%PDF`
        return bytes.length >= 4 &&
            bytes[0] == 0x25 &&
            bytes[1] == 0x50 &&
            bytes[2] == 0x44 &&
            bytes[3] == 0x46;
      case 'png':
        // 89 50 4E 47 0D 0A 1A 0A
        return bytes.length >= 8 &&
            bytes[0] == 0x89 &&
            bytes[1] == 0x50 &&
            bytes[2] == 0x4E &&
            bytes[3] == 0x47 &&
            bytes[4] == 0x0D &&
            bytes[5] == 0x0A &&
            bytes[6] == 0x1A &&
            bytes[7] == 0x0A;
      case 'jpg':
      case 'jpeg':
        // FF D8 FF
        return bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF;
      case 'webp':
        // RIFF....WEBP (bytes 0..3 = 'RIFF', bytes 8..11 = 'WEBP')
        return bytes.length >= 12 &&
            bytes[0] == 0x52 &&
            bytes[1] == 0x49 &&
            bytes[2] == 0x46 &&
            bytes[3] == 0x46 &&
            bytes[8] == 0x57 &&
            bytes[9] == 0x45 &&
            bytes[10] == 0x42 &&
            bytes[11] == 0x50;
      case 'docx':
      case 'xlsx':
        // ZIP header: PK\x03\x04
        return bytes[0] == 0x50 &&
            bytes[1] == 0x4B &&
            bytes[2] == 0x03 &&
            bytes[3] == 0x04;
      case 'doc':
      case 'xls':
        // OLE2 Compound File: D0 CF 11 E0 A1 B1 1A E1
        return bytes.length >= 8 &&
            bytes[0] == 0xD0 &&
            bytes[1] == 0xCF &&
            bytes[2] == 0x11 &&
            bytes[3] == 0xE0 &&
            bytes[4] == 0xA1 &&
            bytes[5] == 0xB1 &&
            bytes[6] == 0x1A &&
            bytes[7] == 0xE1;
      default:
        return false;
    }
  }

  /// Evaluates password strength for high-assurance credential updates.
  /// Returns `null` if strong, otherwise a clear actionable requirement.
  static String? checkStrongPassword(String password) {
    final p = password.trim();
    if (p.length < 8) return 'Password must be at least 8 characters.';
    if (!RegExp(r'[A-Z]').hasMatch(p)) return 'Include at least one uppercase letter (A-Z).';
    if (!RegExp(r'[a-z]').hasMatch(p)) return 'Include at least one lowercase letter (a-z).';
    if (!RegExp(r'[0-9]').hasMatch(p)) return 'Include at least one digit (0-9).';
    if (!RegExp(r'[^A-Za-z0-9]').hasMatch(p)) {
      return 'Include at least one special character (e.g. !@#\$%).';
    }
    return null;
  }

  /// Masks an email or phone identifier for safe diagnostic logging (CWE-532).
  static String redactIdentifier(String raw) {
    final s = raw.trim();
    if (s.isEmpty) return '<empty>';
    final at = s.indexOf('@');
    if (at > 0) {
      final prefix = at == 1 ? '*' : '${s[0]}***';
      return '$prefix${s.substring(at)}';
    }
    if (s.length <= 4) return '****';
    return '${'*' * (s.length - 4)}${s.substring(s.length - 4)}';
  }
}

/// Progressive brute-force protection for authentication attempts (CWE-307).
class LoginRateLimiter {
  LoginRateLimiter({
    this.maxAttempts = 5,
    this.lockoutDuration = const Duration(seconds: 30),
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final int maxAttempts;
  final Duration lockoutDuration;
  final DateTime Function() _clock;

  final Map<String, int> _failures = {};
  final Map<String, DateTime> _lockedUntil = {};

  String _key(String identifier) => identifier.trim().toLowerCase();

  /// Seconds remaining before [identifier] may retry, or `0` if unlocked.
  int secondsLockedOut(String identifier) {
    final k = _key(identifier);
    final until = _lockedUntil[k];
    if (until == null) return 0;
    final remaining = until.difference(_clock()).inSeconds;
    if (remaining <= 0) {
      _lockedUntil.remove(k);
      _failures.remove(k);
      return 0;
    }
    return remaining;
  }

  bool isLockedOut(String identifier) => secondsLockedOut(identifier) > 0;

  /// Records a failed attempt; returns lockout seconds if now locked out.
  int recordFailure(String identifier) {
    final k = _key(identifier);
    final count = (_failures[k] ?? 0) + 1;
    _failures[k] = count;
    if (count >= maxAttempts) {
      final until = _clock().add(lockoutDuration);
      _lockedUntil[k] = until;
      return lockoutDuration.inSeconds;
    }
    return 0;
  }

  /// Clears failure history after a successful authentication.
  void reset(String identifier) {
    final k = _key(identifier);
    _failures.remove(k);
    _lockedUntil.remove(k);
  }
}
