import 'package:flutter/foundation.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppLockService extends ChangeNotifier {
  AppLockService._();
  static final AppLockService instance = AppLockService._();

  static const _enabledKey = 'app_lock_enabled';
  static const _pinKey = 'app_lock_pin';
  static const _biometricKey = 'app_lock_biometric';

  final _auth = LocalAuthentication();

  bool _enabled = false;
  bool _useBiometric = true;
  bool _unlocked = false;
  String? _pin;

  bool get enabled => _enabled;
  bool get useBiometric => _useBiometric;
  bool get unlocked => _unlocked;
  bool get hasPin => _pin != null && _pin!.isNotEmpty;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _enabled = prefs.getBool(_enabledKey) ?? false;
    _useBiometric = prefs.getBool(_biometricKey) ?? true;
    _pin = prefs.getString(_pinKey);
    _unlocked = !_enabled;
    notifyListeners();
  }

  Future<bool> canUseBiometric() async {
    try {
      return await _auth.canCheckBiometrics || await _auth.isDeviceSupported();
    } catch (_) {
      return false;
    }
  }

  Future<bool> authenticateWithBiometric() async {
    if (!_useBiometric) return false;
    try {
      return await _auth.authenticate(
        localizedReason: 'Unlock RupeeRadar',
        options: const AuthenticationOptions(
          stickyAuth: true,
          biometricOnly: false,
        ),
      );
    } catch (_) {
      return false;
    }
  }

  bool verifyPin(String input) => _pin == input;

  Future<void> setPin(String pin) async {
    _pin = pin;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_pinKey, pin);
    notifyListeners();
  }

  Future<void> setEnabled(bool value) async {
    _enabled = value;
    _unlocked = !value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enabledKey, value);
    notifyListeners();
  }

  Future<void> setUseBiometric(bool value) async {
    _useBiometric = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_biometricKey, value);
    notifyListeners();
  }

  void lock() {
    if (!_enabled) return;
    _unlocked = false;
    notifyListeners();
  }

  void unlock() {
    _unlocked = true;
    notifyListeners();
  }
}
