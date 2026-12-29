import 'package:shared_preferences/shared_preferences.dart';
import 'package:superhands_protocol/protocol.dart';

/// Persists the desktop pairing secret token across app restarts.
class PairingStore {
  PairingStore({SharedPreferences? preferences}) : _preferences = preferences;

  static const String _tokenKey = 'superhands_pairing_token_v1';

  SharedPreferences? _preferences;

  Future<SharedPreferences> _prefs() async {
    return _preferences ??= await SharedPreferences.getInstance();
  }

  Future<String> loadOrCreateToken() async {
    final prefs = await _prefs();
    final existing = prefs.getString(_tokenKey);
    if (existing != null && existing.trim().length >= 16) {
      return existing.trim();
    }
    return regenerateToken();
  }

  Future<String> regenerateToken() async {
    final prefs = await _prefs();
    final token = TokenSecurity.generateToken();
    await prefs.setString(_tokenKey, token);
    return token;
  }
}
