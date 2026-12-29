import 'dart:convert';
import 'dart:typed_data';

/// Pure-Dart, JS/Web-safe RFC 9106 **Argon2id** password hasher using
/// 32-bit `(lo, hi)` word pairs for full 64-bit BLAKE2b arithmetic.
///
/// Emits standard PHC format strings:
/// `$argon2id$v=19$m=<memoryKiB>,t=<iterations>,p=<parallelism>$<saltB64>$<hashB64>`
///
/// Default parameters (`m=19456, t=2, p=1` when native/async) align with
/// OWASP Password Storage Cheat Sheet recommendations for Argon2id.
class Argon2id {
  Argon2id._();

  static const int version = 19; // 0x13
  static const int typeArgon2id = 2;
  static const int defaultMemoryKiB = 19456; // 19 MiB (OWASP baseline)
  static const int defaultIterations = 2;
  static const int defaultParallelism = 1;
  static const int defaultHashLength = 32;
  static const int defaultSaltLength = 16;

  static const int _blockWords = 256; // 1024 bytes = 128 x 64-bit words = 256 x uint32
  static const int _blockBytes = 1024;
  static const int _syncPoints = 4;

  /// Returns true when [stored] is a valid PHC-formatted Argon2id hash.
  static bool isArgon2idHash(String stored) {
    return stored.startsWith(r'$argon2id$v=');
  }

  /// Hashes [password] with [salt] using Argon2id and returns a PHC string.
  static String hash(
    String password, {
    required Uint8List salt,
    int memoryKiB = defaultMemoryKiB,
    int iterations = defaultIterations,
    int parallelism = defaultParallelism,
    int hashLength = defaultHashLength,
  }) {
    if (salt.length < 8) {
      throw ArgumentError.value(salt.length, 'salt', 'Salt must be at least 8 bytes.');
    }
    if (iterations < 1) {
      throw ArgumentError.value(iterations, 'iterations', 'Iterations must be >= 1.');
    }
    if (parallelism < 1) {
      throw ArgumentError.value(parallelism, 'parallelism', 'Parallelism must be >= 1.');
    }
    if (memoryKiB < 8 * parallelism) {
      throw ArgumentError.value(
        memoryKiB,
        'memoryKiB',
        'memoryKiB must be >= 8 * parallelism.',
      );
    }

    final digest = deriveKey(
      password: utf8.encode(password),
      salt: salt,
      memoryKiB: memoryKiB,
      iterations: iterations,
      parallelism: parallelism,
      hashLength: hashLength,
    );

    final saltB64 = _b64NoPad(salt);
    final hashB64 = _b64NoPad(digest);
    return '\$argon2id\$v=$version\$m=$memoryKiB,t=$iterations,p=$parallelism\$$saltB64\$$hashB64';
  }

  /// Verifies [password] against a PHC-formatted Argon2id [phcHash] using
  /// constant-time byte comparison.
  static bool verify(String password, String phcHash) {
    final parsed = _parsePhc(phcHash);
    if (parsed == null) return false;
    final actual = deriveKey(
      password: utf8.encode(password),
      salt: parsed.salt,
      memoryKiB: parsed.memoryKiB,
      iterations: parsed.iterations,
      parallelism: parsed.parallelism,
      hashLength: parsed.hash.length,
    );
    return _constantTimeBytesEqual(actual, parsed.hash);
  }

  /// Raw RFC 9106 Argon2id KDF returning [hashLength] derived bytes.
  static Uint8List deriveKey({
    required List<int> password,
    required List<int> salt,
    int memoryKiB = defaultMemoryKiB,
    int iterations = defaultIterations,
    int parallelism = defaultParallelism,
    int hashLength = defaultHashLength,
  }) {
    // 1. Initial 64-byte hash H0.
    final h0Input = BytesBuilder(copy: false);
    void writeU32(int v) {
      final b = Uint8List(4);
      ByteData.sublistView(b).setUint32(0, v & 0xFFFFFFFF, Endian.little);
      h0Input.add(b);
    }

    writeU32(parallelism);
    writeU32(hashLength);
    writeU32(memoryKiB);
    writeU32(iterations);
    writeU32(version);
    writeU32(typeArgon2id);
    writeU32(password.length);
    h0Input.add(password);
    writeU32(salt.length);
    h0Input.add(salt);
    writeU32(0); // secret length
    writeU32(0); // associated data length

    final h0 = _blake2b(h0Input.toBytes(), 64);

    // 2. Allocate memory blocks: m' = 4 * p * floor(m / (4 * p))
    final laneLength = (memoryKiB ~/ (_syncPoints * parallelism)) * _syncPoints;
    final segmentLength = laneLength ~/ _syncPoints;
    final totalBlocks = laneLength * parallelism;
    final memory = Uint32List(totalBlocks * _blockWords);

    final blockSeed = Uint8List(72)..setRange(0, 64, h0);
    final seedView = ByteData.sublistView(blockSeed);

    for (var lane = 0; lane < parallelism; lane++) {
      // Block B[lane][0]
      seedView.setUint32(64, 0, Endian.little);
      seedView.setUint32(68, lane, Endian.little);
      _bytesToU32(_hPrime(blockSeed, _blockBytes), memory, lane * laneLength * _blockWords);

      // Block B[lane][1]
      seedView.setUint32(64, 1, Endian.little);
      seedView.setUint32(68, lane, Endian.little);
      _bytesToU32(
        _hPrime(blockSeed, _blockBytes),
        memory,
        (lane * laneLength + 1) * _blockWords,
      );
    }

    // 3. Fill memory across passes and slices.
    final tmp = Uint32List(_blockWords);
    final zeroBlock = Uint32List(_blockWords);
    final inputBlock = Uint32List(_blockWords);
    final addressBlock = Uint32List(_blockWords);

    void nextAddresses() {
      inputBlock[12] = (inputBlock[12] + 1) & 0xFFFFFFFF;
      if (inputBlock[12] == 0) {
        inputBlock[13] = (inputBlock[13] + 1) & 0xFFFFFFFF;
      }
      _compressBlock(zeroBlock, inputBlock, addressBlock, tmp, false);
      _compressBlock(zeroBlock, addressBlock, addressBlock, tmp, false);
    }

    for (var pass = 0; pass < iterations; pass++) {
      for (var slice = 0; slice < _syncPoints; slice++) {
        for (var lane = 0; lane < parallelism; lane++) {
          final dataIndependent = pass == 0 && slice < 2;
          if (dataIndependent) {
            inputBlock.fillRange(0, _blockWords, 0);
            inputBlock[0] = pass;
            inputBlock[2] = lane;
            inputBlock[4] = slice;
            inputBlock[6] = totalBlocks;
            inputBlock[8] = iterations;
            inputBlock[10] = typeArgon2id;
            inputBlock[12] = 0;
            nextAddresses();
          }

          final startIdx = (pass == 0 && slice == 0) ? 2 : 0;
          for (var idx = startIdx; idx < segmentLength; idx++) {
            final currCol = slice * segmentLength + idx;
            final prevCol = currCol == 0 ? laneLength - 1 : currCol - 1;
            final prevOffset = (lane * laneLength + prevCol) * _blockWords;
            final currOffset = (lane * laneLength + currCol) * _blockWords;

            int j1;
            int j2;
            if (dataIndependent) {
              final addrIdx = idx % 128;
              if (idx > 0 && addrIdx == 0) {
                nextAddresses();
              }
              j1 = addressBlock[addrIdx * 2];
              j2 = addressBlock[addrIdx * 2 + 1];
            } else {
              j1 = memory[prevOffset];
              j2 = memory[prevOffset + 1];
            }

            final refLane = (pass == 0 && slice == 0) ? lane : (j2 % parallelism);
            final refAreaSize = _referenceAreaSize(
              pass: pass,
              slice: slice,
              index: idx,
              sameLane: refLane == lane,
              laneLength: laneLength,
              segmentLength: segmentLength,
            );

            final relPos = _mapJ1ToPosition(j1, refAreaSize);
            final startPos = (pass == 0 || slice == _syncPoints - 1)
                ? 0
                : (slice + 1) * segmentLength;
            final refCol = (startPos + relPos) % laneLength;
            final refOffset = (refLane * laneLength + refCol) * _blockWords;

            _compressMemory(
              memory,
              prevOffset,
              refOffset,
              currOffset,
              tmp,
              xorOutput: pass > 0,
            );
          }
        }
      }
    }

    // 4. Final block C = B[0][q-1] ^ B[1][q-1] ^ ... ^ B[p-1][q-1]
    final finalBlock = Uint32List(_blockWords);
    for (var lane = 0; lane < parallelism; lane++) {
      final lastOffset = (lane * laneLength + (laneLength - 1)) * _blockWords;
      for (var i = 0; i < _blockWords; i++) {
        finalBlock[i] ^= memory[lastOffset + i];
      }
    }

    final finalBytes = Uint8List(_blockBytes);
    final finalView = ByteData.sublistView(finalBytes);
    for (var i = 0; i < _blockWords; i++) {
      finalView.setUint32(i * 4, finalBlock[i], Endian.little);
    }
    return _hPrime(finalBytes, hashLength);
  }

  static int _referenceAreaSize({
    required int pass,
    required int slice,
    required int index,
    required bool sameLane,
    required int laneLength,
    required int segmentLength,
  }) {
    if (pass == 0) {
      if (slice == 0) return index - 1;
      if (sameLane) return slice * segmentLength + index - 1;
      return slice * segmentLength + (index == 0 ? -1 : 0);
    }
    if (sameLane) return laneLength - segmentLength + index - 1;
    return laneLength - segmentLength + (index == 0 ? -1 : 0);
  }

  // Computes floor(W * (1 - floor(J1^2 / 2^32) / 2^32)) using exact 32-bit math.
  static int _mapJ1ToPosition(int j1, int referenceAreaSize) {
    final x = _mul32High(j1, j1); // floor(j1^2 / 2^32)
    final y = _mul32High(referenceAreaSize, x); // floor(W * x / 2^32)
    return referenceAreaSize - 1 - y;
  }

  // Upper 32 bits of unsigned 32x32 -> 64-bit multiplication without overflow in JS.
  static int _mul32High(int a, int b) {
    final au = a & 0xFFFFFFFF;
    final bu = b & 0xFFFFFFFF;
    final aLo = au & 0xFFFF;
    final aHi = au >>> 16;
    final bLo = bu & 0xFFFF;
    final bHi = bu >>> 16;

    final p0 = aLo * bLo;
    final p1 = aLo * bHi;
    final p2 = aHi * bLo;
    final p3 = aHi * bHi;

    final mid = (p0 >>> 16) + (p1 & 0xFFFF) + (p2 & 0xFFFF);
    return (p3 + (p1 >>> 16) + (p2 >>> 16) + (mid >>> 16)) & 0xFFFFFFFF;
  }

  static void _compressMemory(
    Uint32List mem,
    int xOff,
    int yOff,
    int outOff,
    Uint32List r, {
    required bool xorOutput,
  }) {
    final z = Uint32List(_blockWords);
    for (var i = 0; i < _blockWords; i++) {
      final v = mem[xOff + i] ^ mem[yOff + i];
      r[i] = v;
      z[i] = v;
    }
    _permuteBlock(z);
    if (xorOutput) {
      for (var i = 0; i < _blockWords; i++) {
        mem[outOff + i] ^= r[i] ^ z[i];
      }
    } else {
      for (var i = 0; i < _blockWords; i++) {
        mem[outOff + i] = r[i] ^ z[i];
      }
    }
  }

  static void _compressBlock(
    Uint32List x,
    Uint32List y,
    Uint32List out,
    Uint32List r,
    bool xorOutput,
  ) {
    final z = Uint32List(_blockWords);
    for (var i = 0; i < _blockWords; i++) {
      final v = x[i] ^ y[i];
      r[i] = v;
      z[i] = v;
    }
    _permuteBlock(z);
    if (xorOutput) {
      for (var i = 0; i < _blockWords; i++) {
        out[i] ^= r[i] ^ z[i];
      }
    } else {
      for (var i = 0; i < _blockWords; i++) {
        out[i] = r[i] ^ z[i];
      }
    }
  }

  // Applies P across 8 rows then 8 columns of 16x 64-bit words.
  static void _permuteBlock(Uint32List z) {
    // 8 rows (each row is 16 64-bit words = 32 uint32 words)
    for (var i = 0; i < 8; i++) {
      final base = i * 32;
      _p16(
        z,
        base, base + 2, base + 4, base + 6,
        base + 8, base + 10, base + 12, base + 14,
        base + 16, base + 18, base + 20, base + 22,
        base + 24, base + 26, base + 28, base + 30,
      );
    }
    // 8 columns
    for (var i = 0; i < 8; i++) {
      final c = i * 4;
      _p16(
        z,
        c, c + 2, c + 32, c + 34,
        c + 64, c + 66, c + 96, c + 98,
        c + 128, c + 130, c + 160, c + 162,
        c + 192, c + 194, c + 224, c + 226,
      );
    }
  }

  static void _p16(
    Uint32List z,
    int i0, int i1, int i2, int i3,
    int i4, int i5, int i6, int i7,
    int i8, int i9, int i10, int i11,
    int i12, int i13, int i14, int i15,
  ) {
    _g(z, i0, i4, i8, i12);
    _g(z, i1, i5, i9, i13);
    _g(z, i2, i6, i10, i14);
    _g(z, i3, i7, i11, i15);
    _g(z, i0, i5, i10, i15);
    _g(z, i1, i6, i11, i12);
    _g(z, i2, i7, i8, i13);
    _g(z, i3, i4, i9, i14);
  }

  // Argon2 GB mixing function on 64-bit word indices (a,b,c,d) stored as (lo, hi).
  static void _g(Uint32List z, int a, int b, int c, int d) {
    void addMul2(int x, int y) {
      final xLo = z[x];
      final yLo = z[y];
      final lo = _mul32Low(xLo, yLo);
      final hi = _mul32High(xLo, yLo);
      // 2 * (xLo * yLo)
      final tLo = (lo << 1) & 0xFFFFFFFF;
      final tHi = ((hi << 1) | (lo >>> 31)) & 0xFFFFFFFF;
      // x = x + y + 2 * xLo * yLo
      var sumLo = z[x] + z[y];
      var carry = sumLo > 0xFFFFFFFF ? 1 : 0;
      sumLo &= 0xFFFFFFFF;
      var sumHi = (z[x + 1] + z[y + 1] + carry) & 0xFFFFFFFF;
      sumLo += tLo;
      carry = sumLo > 0xFFFFFFFF ? 1 : 0;
      z[x] = sumLo & 0xFFFFFFFF;
      z[x + 1] = (sumHi + tHi + carry) & 0xFFFFFFFF;
    }

    void xorRot(int dst, int src, int rot) {
      final lo = z[dst] ^ z[src];
      final hi = z[dst + 1] ^ z[src + 1];
      if (rot == 32) {
        z[dst] = hi;
        z[dst + 1] = lo;
      } else if (rot < 32) {
        z[dst] = ((lo >>> rot) | (hi << (32 - rot))) & 0xFFFFFFFF;
        z[dst + 1] = ((hi >>> rot) | (lo << (32 - rot))) & 0xFFFFFFFF;
      } else {
        final r = rot - 32;
        z[dst] = ((hi >>> r) | (lo << (32 - r))) & 0xFFFFFFFF;
        z[dst + 1] = ((lo >>> r) | (hi << (32 - r))) & 0xFFFFFFFF;
      }
    }

    addMul2(a, b);
    xorRot(d, a, 32);
    addMul2(c, d);
    xorRot(b, c, 24);
    addMul2(a, b);
    xorRot(d, a, 16);
    addMul2(c, d);
    xorRot(b, c, 63);
  }

  static int _mul32Low(int a, int b) {
    final au = a & 0xFFFFFFFF;
    final bu = b & 0xFFFFFFFF;
    final aLo = au & 0xFFFF;
    final aHi = au >>> 16;
    final bLo = bu & 0xFFFF;
    final bHi = bu >>> 16;
    return (aLo * bLo + (((aLo * bHi + aHi * bLo) & 0xFFFF) << 16)) & 0xFFFFFFFF;
  }

  // RFC 9106 variable-length hash H'(T, X).
  static Uint8List _hPrime(Uint8List input, int outLen) {
    final lenPrefix = Uint8List(4);
    ByteData.sublistView(lenPrefix).setUint32(0, outLen, Endian.little);
    final msg = Uint8List(4 + input.length)
      ..setRange(0, 4, lenPrefix)
      ..setRange(4, 4 + input.length, input);

    if (outLen <= 64) {
      return _blake2b(msg, outLen);
    }

    final out = Uint8List(outLen);
    var v = _blake2b(msg, 64);
    out.setRange(0, 32, v);
    var offset = 32;
    while (outLen - offset > 64) {
      v = _blake2b(v, 64);
      out.setRange(offset, offset + 32, v);
      offset += 32;
    }
    final last = _blake2b(v, outLen - offset);
    out.setRange(offset, outLen, last);
    return out;
  }

  static void _bytesToU32(Uint8List src, Uint32List dst, int dstOffset) {
    final view = ByteData.sublistView(src);
    final words = src.length ~/ 4;
    for (var i = 0; i < words; i++) {
      dst[dstOffset + i] = view.getUint32(i * 4, Endian.little);
    }
  }

  // ===========================================================================
  // Pure-Dart 32-bit-safe BLAKE2b (RFC 7693)
  // ===========================================================================

  static const List<int> _blakeIv = [
    0xF3BCC908, 0x6A09E667, 0x84CAA73B, 0xBB67AE85,
    0xFE94F82B, 0x3C6EF372, 0x5F1D36F1, 0xA54FF53A,
    0xADE682D1, 0x510E527F, 0x2B3E6C1F, 0x9B05688C,
    0xFB41BD6B, 0x1F83D9AB, 0x137E2179, 0x5BE0CD19,
  ];

  static const List<List<int>> _blakeSigma = [
    [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15],
    [14, 10, 4, 8, 9, 15, 13, 6, 1, 12, 0, 2, 11, 7, 5, 3],
    [11, 8, 12, 0, 5, 2, 15, 13, 10, 14, 3, 6, 7, 1, 9, 4],
    [7, 9, 3, 1, 13, 12, 11, 14, 2, 6, 5, 10, 4, 0, 15, 8],
    [9, 0, 5, 7, 2, 4, 10, 15, 14, 1, 11, 12, 6, 8, 3, 13],
    [2, 12, 6, 10, 0, 11, 8, 3, 4, 13, 7, 5, 15, 14, 1, 9],
    [12, 5, 1, 15, 14, 13, 4, 10, 0, 7, 6, 3, 9, 2, 8, 11],
    [13, 11, 7, 14, 12, 1, 3, 9, 5, 0, 15, 4, 8, 6, 2, 10],
    [6, 15, 14, 9, 11, 3, 0, 8, 12, 2, 13, 7, 1, 4, 10, 5],
    [10, 2, 8, 4, 7, 6, 1, 5, 15, 11, 9, 14, 3, 12, 13, 0],
    [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15],
    [14, 10, 4, 8, 9, 15, 13, 6, 1, 12, 0, 2, 11, 7, 5, 3],
  ];

  static Uint8List _blake2b(List<int> input, int outLen) {
    final h = Uint32List.fromList(_blakeIv);
    h[0] ^= 0x01010000 ^ outLen;

    var offset = 0;
    var tLo = 0;
    var tHi = 0;
    final block = Uint8List(128);

    while (input.length - offset > 128) {
      block.setRange(0, 128, input, offset);
      offset += 128;
      final sum = tLo + 128;
      tLo = sum & 0xFFFFFFFF;
      if (sum > 0xFFFFFFFF) tHi = (tHi + 1) & 0xFFFFFFFF;
      _blake2bCompress(h, block, tLo, tHi, false);
    }

    block.fillRange(0, 128, 0);
    final remaining = input.length - offset;
    block.setRange(0, remaining, input, offset);
    final sum = tLo + remaining;
    tLo = sum & 0xFFFFFFFF;
    if (sum > 0xFFFFFFFF) tHi = (tHi + 1) & 0xFFFFFFFF;
    _blake2bCompress(h, block, tLo, tHi, true);

    final out = Uint8List(64);
    final outView = ByteData.sublistView(out);
    for (var i = 0; i < 16; i++) {
      outView.setUint32(i * 4, h[i], Endian.little);
    }
    return Uint8List.fromList(out.sublist(0, outLen));
  }

  static void _blake2bCompress(
    Uint32List h,
    Uint8List block,
    int tLo,
    int tHi,
    bool isLast,
  ) {
    final m = Uint32List(32);
    final view = ByteData.sublistView(block);
    for (var i = 0; i < 32; i++) {
      m[i] = view.getUint32(i * 4, Endian.little);
    }

    final v = Uint32List(32);
    for (var i = 0; i < 16; i++) {
      v[i] = h[i];
      v[i + 16] = _blakeIv[i];
    }
    v[24] ^= tLo;
    v[25] ^= tHi;
    if (isLast) {
      v[28] ^= 0xFFFFFFFF;
      v[29] ^= 0xFFFFFFFF;
    }

    void add64(int dst, int src) {
      final sumLo = v[dst] + v[src];
      v[dst] = sumLo & 0xFFFFFFFF;
      v[dst + 1] = (v[dst + 1] + v[src + 1] + (sumLo > 0xFFFFFFFF ? 1 : 0)) & 0xFFFFFFFF;
    }

    void addM(int dst, int mIdx) {
      final sumLo = v[dst] + m[mIdx];
      v[dst] = sumLo & 0xFFFFFFFF;
      v[dst + 1] = (v[dst + 1] + m[mIdx + 1] + (sumLo > 0xFFFFFFFF ? 1 : 0)) & 0xFFFFFFFF;
    }

    void xorRot(int dst, int src, int rot) {
      final lo = v[dst] ^ v[src];
      final hi = v[dst + 1] ^ v[src + 1];
      if (rot == 32) {
        v[dst] = hi;
        v[dst + 1] = lo;
      } else if (rot < 32) {
        v[dst] = ((lo >>> rot) | (hi << (32 - rot))) & 0xFFFFFFFF;
        v[dst + 1] = ((hi >>> rot) | (lo << (32 - rot))) & 0xFFFFFFFF;
      } else {
        final r = rot - 32;
        v[dst] = ((hi >>> r) | (lo << (32 - r))) & 0xFFFFFFFF;
        v[dst + 1] = ((lo >>> r) | (hi << (32 - r))) & 0xFFFFFFFF;
      }
    }

    void g(int a, int b, int c, int d, int mx, int my) {
      add64(a, b);
      addM(a, mx * 2);
      xorRot(d, a, 32);
      add64(c, d);
      xorRot(b, c, 24);
      add64(a, b);
      addM(a, my * 2);
      xorRot(d, a, 16);
      add64(c, d);
      xorRot(b, c, 63);
    }

    for (var i = 0; i < 12; i++) {
      final s = _blakeSigma[i];
      g(0, 8, 16, 24, s[0], s[1]);
      g(2, 10, 18, 26, s[2], s[3]);
      g(4, 12, 20, 28, s[4], s[5]);
      g(6, 14, 22, 30, s[6], s[7]);
      g(0, 10, 20, 30, s[8], s[9]);
      g(2, 12, 22, 24, s[10], s[11]);
      g(4, 14, 16, 26, s[12], s[13]);
      g(6, 8, 18, 28, s[14], s[15]);
    }

    for (var i = 0; i < 16; i++) {
      h[i] ^= v[i] ^ v[i + 16];
    }
  }

  static String _b64NoPad(Uint8List bytes) => base64.encode(bytes).replaceAll('=', '');

  static Uint8List _b64DecodeNoPad(String s) {
    final normalized = s.replaceAll('-', '+').replaceAll('_', '/');
    final padLen = (4 - (normalized.length % 4)) % 4;
    return base64.decode(normalized + ('=' * padLen));
  }

  static bool _constantTimeBytesEqual(Uint8List a, Uint8List b) {
    var diff = a.length ^ b.length;
    final len = a.length > b.length ? a.length : b.length;
    for (var i = 0; i < len; i++) {
      final av = i < a.length ? a[i] : 0;
      final bv = i < b.length ? b[i] : 0;
      diff |= av ^ bv;
    }
    return diff == 0;
  }

  static _ParsedArgon2id? _parsePhc(String phc) {
    final parts = phc.split(r'$');
    if (parts.length != 6 || parts[1] != 'argon2id') return null;
    if (parts[2] != 'v=$version') return null;

    int? m, t, p;
    for (final kv in parts[3].split(',')) {
      final pair = kv.split('=');
      if (pair.length != 2) return null;
      final val = int.tryParse(pair[1]);
      if (val == null || val <= 0) return null;
      switch (pair[0]) {
        case 'm':
          m = val;
        case 't':
          t = val;
        case 'p':
          p = val;
        default:
          return null;
      }
    }
    if (m == null || t == null || p == null) return null;
    // Guard against DoS from tampered PHC parameters.
    if (m > 262144 || t > 16 || p > 16 || m < 8 * p) return null;

    try {
      final salt = _b64DecodeNoPad(parts[4]);
      final hash = _b64DecodeNoPad(parts[5]);
      if (salt.length < 8 || hash.length < 16) return null;
      return _ParsedArgon2id(m, t, p, salt, hash);
    } catch (_) {
      return null;
    }
  }
}

class _ParsedArgon2id {
  final int memoryKiB;
  final int iterations;
  final int parallelism;
  final Uint8List salt;
  final Uint8List hash;
  const _ParsedArgon2id(
    this.memoryKiB,
    this.iterations,
    this.parallelism,
    this.salt,
    this.hash,
  );
}
