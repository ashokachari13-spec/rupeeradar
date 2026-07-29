import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Tracks whether the first-run user guide has been completed.
class UserGuideService extends ChangeNotifier {
  UserGuideService._();
  static final UserGuideService instance = UserGuideService._();

  static const _seenKey = 'user_guide_seen_v1';

  bool _loaded = false;
  bool _hasSeen = false;

  bool get isLoaded => _loaded;
  bool get hasSeen => _hasSeen;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _hasSeen = prefs.getBool(_seenKey) ?? false;
    _loaded = true;
    notifyListeners();
  }

  Future<void> markSeen() async {
    if (_hasSeen) return;
    _hasSeen = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_seenKey, true);
    notifyListeners();
  }
}
