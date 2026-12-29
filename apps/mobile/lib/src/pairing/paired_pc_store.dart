import 'package:shared_preferences/shared_preferences.dart';
import 'package:superhands_protocol/protocol.dart';

/// Persists the paired PC record locally so the phone reconnects automatically.
class PairedPcStore {
  PairedPcStore({SharedPreferences? preferences}) : _preferences = preferences;

  static const String _payloadKey = 'superhands_paired_pc_v1';
  static const String _lastIpKey = 'superhands_last_working_ip_v1';

  SharedPreferences? _preferences;

  Future<SharedPreferences> _prefs() async {
    return _preferences ??= await SharedPreferences.getInstance();
  }

  Future<PairingPayload?> load() async {
    final prefs = await _prefs();
    final raw = prefs.getString(_payloadKey);
    if (raw == null || raw.isEmpty) {
      return null;
    }
    try {
      return PairingPayload.decode(raw);
    } on ProtocolException {
      return null;
    }
  }

  Future<String?> loadLastWorkingIp() async {
    final prefs = await _prefs();
    final ip = prefs.getString(_lastIpKey);
    if (ip == null || ip.trim().isEmpty) {
      return null;
    }
    return ip.trim();
  }

  Future<void> save(PairingPayload payload, {String? lastWorkingIp}) async {
    final prefs = await _prefs();
    await prefs.setString(_payloadKey, payload.encode());
    if (lastWorkingIp != null && lastWorkingIp.trim().isNotEmpty) {
      await prefs.setString(_lastIpKey, lastWorkingIp.trim());
    }
  }

  Future<void> forget() async {
    final prefs = await _prefs();
    await prefs.remove(_payloadKey);
    await prefs.remove(_lastIpKey);
  }
}
