import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Owner PIN protecting Récap/analytics on a shared kitchen
/// tablet. Only a salted SHA-256 hash is stored (never the PIN).
/// This is a casual-access lock for staff, not a substitute for
/// account security: anyone with device file access could reset
/// it, which is documented in Réglages.
class RecapPin {
  static const _saltKey = 'directo.recapPinSalt';
  static const _hashKey = 'directo.recapPinHash';

  static String _hash(String salt, String pin) =>
      sha256.convert(utf8.encode('$salt:$pin')).toString();

  static bool isValidFormat(String pin) =>
      RegExp(r'^\d{4,6}$').hasMatch(pin);

  static Future<bool> hasPin() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_hashKey) != null;
  }

  static Future<void> setPin(String pin) async {
    assert(isValidFormat(pin));
    final rng = Random.secure();
    final salt = base64UrlEncode(
        List<int>.generate(16, (_) => rng.nextInt(256)));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_saltKey, salt);
    await prefs.setString(_hashKey, _hash(salt, pin));
  }

  static Future<bool> verify(String pin) async {
    final prefs = await SharedPreferences.getInstance();
    final salt = prefs.getString(_saltKey);
    final hash = prefs.getString(_hashKey);
    if (salt == null || hash == null) return false;
    return _hash(salt, pin) == hash;
  }

  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_saltKey);
    await prefs.remove(_hashKey);
  }
}
