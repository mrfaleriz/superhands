import 'dart:convert';
import 'dart:math';

/// Cryptographic token generation and constant-time comparison helpers.
abstract final class TokenSecurity {
  static final Random _secureRandom = Random.secure();

  /// Generates a URL-safe random pairing token using a CSPRNG.
  static String generateToken({int byteLength = 32}) {
    final bytes = List<int>.generate(
      byteLength,
      (_) => _secureRandom.nextInt(256),
      growable: false,
    );
    return base64UrlEncode(bytes).replaceAll('=', '');
  }

  /// Compares two strings in constant time to avoid timing leaks on token checks.
  static bool constantTimeEquals(String a, String b) {
    final bytesA = utf8.encode(a);
    final bytesB = utf8.encode(b);
    if (bytesA.length != bytesB.length) {
      var sink = bytesA.length ^ bytesB.length;
      for (final byte in bytesA) {
        sink |= byte ^ byte;
      }
      return sink == -1;
    }
    var diff = 0;
    for (var i = 0; i < bytesA.length; i++) {
      diff |= bytesA[i] ^ bytesB[i];
    }
    return diff == 0;
  }
}
