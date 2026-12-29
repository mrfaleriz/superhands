import 'package:shared_preferences/shared_preferences.dart';

/// Persists mobile cursor sensitivity, scroll speed, default camera, and guide flags.
class ControlSettingsStore {
  ControlSettingsStore({SharedPreferences? preferences})
      : _preferences = preferences;

  static const String _sensitivityKey = 'superhands_sensitivity_v1';
  static const String _scrollSpeedKey = 'superhands_scroll_speed_v1';
  static const String _defaultFrontCameraKey = 'superhands_default_front_cam_v1';
  static const String _guideSeenKey = 'superhands_guide_seen_v1';

  static const double minSensitivity = 0.4;
  static const double maxSensitivity = 2.5;
  static const double defaultSensitivity = 1.0;

  static const double minScrollSpeed = 0.4;
  static const double maxScrollSpeed = 2.5;
  static const double defaultScrollSpeed = 1.0;

  SharedPreferences? _preferences;

  Future<SharedPreferences> _prefs() async {
    return _preferences ??= await SharedPreferences.getInstance();
  }

  Future<double> loadSensitivity() async {
    final prefs = await _prefs();
    final raw = prefs.getDouble(_sensitivityKey);
    return raw == null
        ? defaultSensitivity
        : raw.clamp(minSensitivity, maxSensitivity);
  }

  Future<void> saveSensitivity(double value) async {
    final prefs = await _prefs();
    await prefs.setDouble(
      _sensitivityKey,
      value.clamp(minSensitivity, maxSensitivity),
    );
  }

  Future<double> loadScrollSpeed() async {
    final prefs = await _prefs();
    final raw = prefs.getDouble(_scrollSpeedKey);
    return raw == null
        ? defaultScrollSpeed
        : raw.clamp(minScrollSpeed, maxScrollSpeed);
  }

  Future<void> saveScrollSpeed(double value) async {
    final prefs = await _prefs();
    await prefs.setDouble(
      _scrollSpeedKey,
      value.clamp(minScrollSpeed, maxScrollSpeed),
    );
  }

  Future<bool> loadDefaultFrontCamera() async {
    final prefs = await _prefs();
    return prefs.getBool(_defaultFrontCameraKey) ?? true;
  }

  Future<void> saveDefaultFrontCamera(bool useFront) async {
    final prefs = await _prefs();
    await prefs.setBool(_defaultFrontCameraKey, useFront);
  }

  Future<bool> loadGuideSeen() async {
    final prefs = await _prefs();
    return prefs.getBool(_guideSeenKey) ?? false;
  }

  Future<void> saveGuideSeen(bool seen) async {
    final prefs = await _prefs();
    await prefs.setBool(_guideSeenKey, seen);
  }
}
