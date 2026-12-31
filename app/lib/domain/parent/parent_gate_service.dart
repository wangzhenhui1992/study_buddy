import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

import '../models/domain_entities.dart';

/// Supported arithmetic operations for the Parent Gate fallback math challenge.
enum ParentMathOperation {
  multiplication('×'),
  division('÷');

  const ParentMathOperation(this.symbol);

  final String symbol;
}

/// Active verification mode shown inside the Parent Gate modal.
enum ParentGateChallengeMode {
  pin,
  mathFallback,
}

/// Immutable two-digit multiplication or exact-integer division challenge used
/// when no 4-digit PIN is configured or when a parent selects "Forgot PIN".
class ParentMathChallenge {
  const ParentMathChallenge({
    required this.leftOperand,
    required this.rightOperand,
    required this.operation,
    required this.expectedAnswer,
  });

  final int leftOperand;
  final int rightOperand;
  final ParentMathOperation operation;
  final int expectedAnswer;

  String get operatorSymbol => operation.symbol;

  String get promptText => '$leftOperand ${operation.symbol} $rightOperand = ?';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ParentMathChallenge &&
          leftOperand == other.leftOperand &&
          rightOperand == other.rightOperand &&
          operation == other.operation &&
          expectedAnswer == other.expectedAnswer;

  @override
  int get hashCode =>
      Object.hash(leftOperand, rightOperand, operation, expectedAnswer);
}

/// Pure-Dart Parent Gate cryptography & offline challenge service.
///
/// Security & child-safety properties:
/// - 4-digit local PINs are hashed with per-PIN random 128-bit salts using
///   RFC-6234 SHA-256 (`sha256$<32-hex-salt>$<64-hex-digest>`); plaintext PINs
///   are NEVER persisted.
/// - PIN verification uses constant-time byte XOR comparison.
/// - Unset or forgotten PINs fall back to two-digit multiplication/exact
///   division challenges (e.g. `14 × 7 = 98`, `84 ÷ 6 = 14`) so young kids
///   cannot stumble in, while parents are never permanently locked out offline.
class ParentGateService {
  ParentGateService({
    Random? random,
  }) : _random = random ?? Random.secure();

  static const String kHashScheme = 'sha256';
  static const int kSaltByteLength = 16;
  static const int kDigestHexLength = 64;
  static final RegExp kPinPattern = RegExp(r'^\d{4}$');
  static final RegExp _hexPattern = RegExp(r'^[0-9a-f]+$');

  /// Non-trivial two-digit left operands (`12..29`, excluding multiples of 10).
  static const List<int> _kMultiplicationLefts = <int>[
    12, 13, 14, 15, 16, 17, 18, 19,
    21, 22, 23, 24, 25, 26, 27, 28, 29,
  ];

  /// Single-digit multipliers (`4..9`) yielding non-trivial mental math for young kids.
  static const List<int> _kMultiplicationRights = <int>[4, 6, 7, 8, 9];

  /// Precomputed exact-integer two-digit division pairs `(dividend, divisor, quotient)`
  /// where `dividend` is two digits (`42..98`), `divisor` in `3..9`, `quotient >= 11`,
  /// and `dividend % 10 != 0`.
  static const List<(int, int, int)> _kDivisionTriples = <(int, int, int)>[
    (42, 3, 14),
    (48, 3, 16),
    (51, 3, 17),
    (54, 3, 18),
    (57, 3, 19),
    (63, 3, 21),
    (72, 3, 24),
    (78, 3, 26),
    (84, 3, 28),
    (48, 4, 12),
    (52, 4, 13),
    (56, 4, 14),
    (64, 4, 16),
    (68, 4, 17),
    (72, 4, 18),
    (76, 4, 19),
    (84, 4, 21),
    (92, 4, 23),
    (96, 4, 24),
    (66, 6, 11),
    (72, 6, 12),
    (78, 6, 13),
    (84, 6, 14),
    (96, 6, 16),
    (77, 7, 11),
    (84, 7, 12),
    (91, 7, 13),
    (98, 7, 14),
    (88, 8, 11),
    (96, 8, 12),
    (99, 9, 11),
  ];

  final Random _random;

  /// Returns `true` iff [pin] is strictly a 4-digit numeric string (`0000`..`9999`).
  bool isValidPinFormat(String pin) => kPinPattern.hasMatch(pin);

  /// Returns `true` iff [storedPinHash] is a well-formed `sha256$<salt>$<digest>` record.
  bool hasConfiguredPin(String? storedPinHash) =>
      _parseSaltedHash(storedPinHash) != null;

  /// Resolves which challenge mode should be displayed given [settings] and
  /// whether the parent tapped "Forgot PIN".
  ParentGateChallengeMode resolveChallengeMode(
    ParentSettingsRecord? settings, {
    bool forgotPin = false,
  }) {
    if (forgotPin || !hasConfiguredPin(settings?.pinHash)) {
      return ParentGateChallengeMode.mathFallback;
    }
    return ParentGateChallengeMode.pin;
  }

  /// Hashes a 4-digit [pin] with a 128-bit random salt (or deterministic
  /// [saltHex] override for tests) in self-describing format:
  /// `sha256$<salt>$<digest>`.
  String hashPin(String pin, {String? saltHex}) {
    if (!isValidPinFormat(pin)) {
      throw ArgumentError.value(
        pin,
        'pin',
        'Parent PIN must be strictly 4 digits',
      );
    }

    final salt = saltHex == null ? _generateSaltHex() : saltHex.toLowerCase();
    if (salt.isEmpty || salt.contains(r'$') || !_hexPattern.hasMatch(salt)) {
      throw ArgumentError.value(
        saltHex,
        'saltHex',
        'Salt must be non-empty lowercase hexadecimal without \$',
      );
    }

    final digest = _computeDigestHex(salt: salt, pin: pin);
    return '$kHashScheme\$$salt\$$digest';
  }

  /// Verifies [inputPin] against [storedPinHash] using constant-time byte XOR
  /// comparison. Returns `false` for malformed input or malformed stored hash.
  bool verifyPin({
    required String inputPin,
    required String? storedPinHash,
  }) {
    if (!isValidPinFormat(inputPin)) {
      return false;
    }
    final parsed = _parseSaltedHash(storedPinHash);
    if (parsed == null) {
      return false;
    }
    final actualDigest = _computeDigestHex(salt: parsed.salt, pin: inputPin);
    return _constantTimeAsciiEquals(actualDigest, parsed.digest);
  }

  /// Generates a parent-friendly, child-resistant two-digit multiplication or
  /// exact-integer division challenge. Pass an explicit [random] or construct
  /// [ParentGateService] with a seeded `Random(seed)` for deterministic tests.
  ParentMathChallenge generateMathChallenge({
    ParentMathOperation? operation,
    Random? random,
  }) {
    final rng = random ?? _random;
    final op = operation ??
        (rng.nextBool()
            ? ParentMathOperation.multiplication
            : ParentMathOperation.division);

    if (op == ParentMathOperation.multiplication) {
      final left =
          _kMultiplicationLefts[rng.nextInt(_kMultiplicationLefts.length)];
      final right =
          _kMultiplicationRights[rng.nextInt(_kMultiplicationRights.length)];
      return ParentMathChallenge(
        leftOperand: left,
        rightOperand: right,
        operation: ParentMathOperation.multiplication,
        expectedAnswer: left * right,
      );
    }

    final triple = _kDivisionTriples[rng.nextInt(_kDivisionTriples.length)];
    return ParentMathChallenge(
      leftOperand: triple.$1,
      rightOperand: triple.$2,
      operation: ParentMathOperation.division,
      expectedAnswer: triple.$3,
    );
  }

  /// Validates the parent's raw text answer against [challenge].
  bool verifyMathChallenge(ParentMathChallenge challenge, String rawInput) {
    final parsed = int.tryParse(rawInput.trim());
    return parsed != null && parsed == challenge.expectedAnswer;
  }

  String _generateSaltHex() {
    final buffer = StringBuffer();
    for (var i = 0; i < kSaltByteLength; i++) {
      final byte = _random.nextInt(256);
      buffer.write(byte.toRadixString(16).padLeft(2, '0'));
    }
    return buffer.toString();
  }

  String _computeDigestHex({required String salt, required String pin}) {
    return sha256.convert(utf8.encode('$salt:$pin')).toString().toLowerCase();
  }

  ({String salt, String digest})? _parseSaltedHash(String? storedPinHash) {
    if (storedPinHash == null || storedPinHash.isEmpty) {
      return null;
    }
    final parts = storedPinHash.split(r'$');
    if (parts.length != 3) {
      return null;
    }
    final scheme = parts[0];
    final salt = parts[1];
    final digest = parts[2].toLowerCase();
    if (scheme != kHashScheme ||
        salt.isEmpty ||
        digest.length != kDigestHexLength ||
        !_hexPattern.hasMatch(digest)) {
      return null;
    }
    return (salt: salt, digest: digest);
  }

  bool _constantTimeAsciiEquals(String a, String b) {
    final bytesA = utf8.encode(a);
    final bytesB = utf8.encode(b);
    var diff = bytesA.length ^ bytesB.length;
    final maxLen = bytesA.length > bytesB.length ? bytesA.length : bytesB.length;
    for (var i = 0; i < maxLen; i++) {
      final byteA = i < bytesA.length ? bytesA[i] : 0;
      final byteB = i < bytesB.length ? bytesB[i] : 0;
      diff |= byteA ^ byteB;
    }
    return diff == 0;
  }
}
