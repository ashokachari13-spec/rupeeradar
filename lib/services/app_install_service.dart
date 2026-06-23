import 'package:shared_preferences/shared_preferences.dart';

class AppInstallService {
  AppInstallService._();
  static final AppInstallService instance = AppInstallService._();

  static const _storageKey = 'install_timestamp';

  DateTime? _installTime;

  Future<DateTime> getInstallTime() async {
    if (_installTime != null) return _installTime!;

    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getString(_storageKey);
    if (stored != null) {
      _installTime = DateTime.parse(stored);
      return _installTime!;
    }

    _installTime = DateTime.now();
    await prefs.setString(_storageKey, _installTime!.toIso8601String());
    return _installTime!;
  }

  bool isAfterInstall(DateTime timestamp) {
    if (_installTime == null) return true;
    return !timestamp.isBefore(_installTime!);
  }

  Future<void> initialize() async {
    await getInstallTime();
  }
}
