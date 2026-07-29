import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ProfileService extends ChangeNotifier {
  ProfileService._();
  static final ProfileService instance = ProfileService._();

  static const _nameKey = 'profile_name';
  static const _emailKey = 'profile_email';
  static const _dobKey = 'profile_dob_ms';
  static const _setupCompleteKey = 'profile_setup_complete';

  String _name = 'RupeeRadar User';
  String _email = '';
  DateTime? _dateOfBirth;
  bool _setupComplete = false;

  String get name => _name;
  String get email => _email;
  DateTime? get dateOfBirth => _dateOfBirth;
  bool get isSetupComplete => _setupComplete;

  /// True when local profile has no real user details (typical after reinstall).
  bool get isUnset =>
      (_name.trim().isEmpty || _name == 'RupeeRadar User') &&
      _email.trim().isEmpty &&
      _dateOfBirth == null;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _name = prefs.getString(_nameKey) ?? _name;
    _email = prefs.getString(_emailKey) ?? _email;
    final dobMs = prefs.getInt(_dobKey);
    _dateOfBirth = dobMs != null
        ? DateTime.fromMillisecondsSinceEpoch(dobMs)
        : null;
    _setupComplete = prefs.getBool(_setupCompleteKey) ?? false;
    if (!_setupComplete &&
        (_name != 'RupeeRadar User' || _email.isNotEmpty || _dateOfBirth != null)) {
      _setupComplete = true;
      await prefs.setBool(_setupCompleteKey, true);
    }
    notifyListeners();
  }

  Future<void> setName(String value) async {
    _name = value.trim().isEmpty ? 'RupeeRadar User' : value.trim();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_nameKey, _name);
    notifyListeners();
  }

  Future<void> setEmail(String value) async {
    _email = value.trim();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_emailKey, _email);
    notifyListeners();
  }

  Future<void> setDateOfBirth(DateTime? value) async {
    _dateOfBirth = value;
    final prefs = await SharedPreferences.getInstance();
    if (value == null) {
      await prefs.remove(_dobKey);
    } else {
      await prefs.setInt(_dobKey, value.millisecondsSinceEpoch);
    }
    notifyListeners();
  }

  Future<void> saveProfile({
    required String name,
    required String email,
    DateTime? dateOfBirth,
  }) async {
    _name = name.trim().isEmpty ? 'RupeeRadar User' : name.trim();
    _email = email.trim();
    _dateOfBirth = dateOfBirth;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_nameKey, _name);
    await prefs.setString(_emailKey, _email);
    if (dateOfBirth == null) {
      await prefs.remove(_dobKey);
    } else {
      await prefs.setInt(_dobKey, dateOfBirth.millisecondsSinceEpoch);
    }
    _setupComplete = true;
    await prefs.setBool(_setupCompleteKey, true);
    notifyListeners();
  }

  /// Restores profile fields from a backup without changing other app logic.
  Future<void> restoreFromBackup({
    required String name,
    required String email,
    DateTime? dateOfBirth,
    bool setupComplete = true,
  }) async {
    await saveProfile(name: name, email: email, dateOfBirth: dateOfBirth);
    if (!setupComplete) {
      _setupComplete = false;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_setupCompleteKey, false);
      notifyListeners();
    }
  }
}
