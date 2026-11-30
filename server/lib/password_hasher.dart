import 'dart:convert';
import 'dart:isolate';
import 'dart:math';
import 'package:cryptography/cryptography.dart';

List<int> secureBytes(int length) {
  final random = Random.secure();
  return List<int>.generate(length, (_) => random.nextInt(256));
}

class PasswordHasher {
  const PasswordHasher({this.iterations = 600000});
  final int iterations;

  Future<String> hash(String password) async {
    final salt = secureBytes(16);
    final key = await _derive(password, salt, iterations);
    return [
      'pbkdf2-sha256',
      iterations.toString(),
      base64Encode(salt),
      base64Encode(key),
    ].join(':');
  }

  Future<bool> verify(String password, String? encoded) async {
    var salt = List<int>.filled(16, 0);
    var expected = List<int>.filled(32, 0);
    var rounds = iterations;
    var valid = false;
    if (encoded != null) {
      try {
        final parts = encoded.split(':');
        if (parts.length == 4 && parts[0] == 'pbkdf2-sha256') {
          rounds = int.parse(parts[1]);
          salt = base64Decode(parts[2]);
          expected = base64Decode(parts[3]);
          valid =
              rounds > 0 &&
              rounds <= 2000000 &&
              salt.length == 16 &&
              expected.length == 32;
        }
      } on FormatException {
        valid = false;
      }
    }
    if (!valid) {
      rounds = iterations;
      salt = List<int>.filled(16, 0);
      expected = List<int>.filled(32, 0);
    }
    // Hash unknown accounts too. Password work runs outside the HTTP isolate.
    final actual = await _derive(password, salt, rounds);
    var difference = 0;
    for (var i = 0; i < 32; i++) {
      difference |= actual[i] ^ expected[i];
    }
    return valid && difference == 0;
  }

  static Future<List<int>> _derive(
    String password,
    List<int> salt,
    int rounds,
  ) => Isolate.run(() async {
    final key = await Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: rounds,
      bits: 256,
    ).deriveKeyFromPassword(password: password, nonce: salt);
    return key.extractBytes();
  });
}
