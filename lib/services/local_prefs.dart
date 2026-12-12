import 'package:flutter/foundation.dart' show debugPrint;
import 'package:hive_ce/hive.dart';

/// إعدادات على مستوى الجهاز (الثيم واللغة). بتتخزن محليًا في Hive ومش في
/// Firestore، عشان تشتغل قبل تسجيل الدخول.
///
/// لازم تتنادى `Hive.initFlutter()` الأول، وبعدها `LocalPrefs.instance.init()`
/// قبل `runApp`.
class LocalPrefs {
  LocalPrefs._();
  static final LocalPrefs instance = LocalPrefs._();

  static const String _boxName = 'prefs';
  static const String _themeKey = 'themeMode';
  static const String _localeKey = 'localeCode';

  /// القيم المسموحة للثيم
  static const String themeSystem = 'system';
  static const String themeLight = 'light';
  static const String themeDark = 'dark';
  static const List<String> _themeModes = [themeSystem, themeLight, themeDark];

  Box<String>? _box;

  /// بتفتح الـ box. لو الملف بايظ (مثلاً اتقفل التطبيق في نص الكتابة) بنمسحه
  /// ونبدأ من جديد، لأن الإعدادات دي مش حرجة (الافتراضي: ثيم وإعدادات الجهاز).
  Future<void> init() async {
    final existing = _box;
    if (existing != null && existing.isOpen) return;
    try {
      _box = await Hive.openBox<String>(_boxName);
    } catch (e) {
      debugPrint('LocalPrefs: failed to open box, resetting. $e');
      try {
        await Hive.deleteBoxFromDisk(_boxName);
        _box = await Hive.openBox<String>(_boxName);
      } catch (e2) {
        // آخر حل: نكمّل من غير تخزين (كل الـ getters بترجّع الافتراضي)
        debugPrint('LocalPrefs: giving up on storage. $e2');
        _box = null;
      }
    }
  }

  // ---------------- الثيم ----------------

  /// 'system' | 'light' | 'dark' (الافتراضي system)
  String get themeMode {
    final v = _box?.get(_themeKey);
    return v != null && _themeModes.contains(v) ? v : themeSystem;
  }

  Future<void> setThemeMode(String mode) async {
    if (!_themeModes.contains(mode)) return;
    await _box?.put(_themeKey, mode);
  }

  // ---------------- اللغة ----------------

  /// 'ar' | 'en' | null (null = لغة الجهاز)
  String? get localeCode {
    final v = _box?.get(_localeKey);
    return v == null || v.isEmpty ? null : v;
  }

  /// null بيمسح الاختيار (يرجع للغة الجهاز)
  Future<void> setLocaleCode(String? code) async {
    final box = _box;
    if (box == null) return;
    if (code == null || code.isEmpty) {
      await box.delete(_localeKey);
    } else {
      await box.put(_localeKey, code);
    }
  }
}