import 'dart:async';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:hive_ce/hive.dart';
import '../models/app_models.dart';
import 'local_prefs.dart';

/// اللي اتقرا من الكاش المحلي لمستخدم معيّن
class CachedUserData {
  /// null لو مستند المستخدم (الميزانية + الإعدادات) عمره ما اتحفظ في الكاش
  final double? monthlyBudget;
  final UserSettings? settings;
  final List<MeterRecord> records;
  final List<ApplianceItem> appliances;

  const CachedUserData({
    required this.monthlyBudget,
    required this.settings,
    required this.records,
    required this.appliances,
  });

  /// الإعدادات اتحمّلت قبل كده من Firestore واتخزنت (يعني ينفع نعرض الشاشة فورًا)
  bool get hasUserDoc => settings != null;
}

/// كاش محلي بـ Hive لبيانات المستخدم الحالي (Firestore هو مصدر الحقيقة).
///
/// لكل مستخدم 3 boxes باسم فيه الـ uid:
///   readings_<uid>   -> MeterRecord بمفتاح الـ id
///   appliances_<uid> -> ApplianceItem بمفتاح الـ id
///   user_<uid>       -> 'budget' (double) و 'settings' (UserSettings)
///
/// قواعد الأمان:
/// - مفيش غير مستخدم واحد مفتوح في نفس الوقت. فتح مستخدم تاني بيقفل الأول.
/// - كل عملية كتابة بتاخد الـ uid، ولو مش هو المستخدم المفتوح دلوقتي بتتجاهل،
///   فبيانات مستخدم عمرها ما تتكتب في box مستخدم تاني.
/// - أي خطأ في التخزين المحلي مبيعطّلش التطبيق (الكاش اختياري).
class LocalCache {
  String? _uid;
  Box<MeterRecord>? _readings;
  Box<ApplianceItem>? _appliances;
  Box<dynamic>? _user;

  static const String _budgetKey = 'budget';
  static const String _settingsKey = 'settings';

  /// بنفّذ العمليات واحدة ورا واحدة عشان فتح/قفل/كتابة ميتداخلوش
  Future<void> _lock = Future<void>.value();

  Future<T> _synchronized<T>(Future<T> Function() action) {
    final completer = Completer<T>();
    _lock = _lock.then((_) async {
      try {
        completer.complete(await action());
      } catch (e, s) {
        completer.completeError(e, s);
      }
    });
    return completer.future;
  }

  /// أسماء الـ boxes لازم تكون حروف وأرقام و _ بس، وهايف بيحوّلها لحروف صغيرة
  /// (يعني uid بيختلف في حالة الحروف بس كان ممكن يشاور على نفس الـ box).
  /// فبنحوّل الـ uid لـ hex عشان الاسم يكون فريد وآمن دايمًا.
  static String _suffix(String uid) =>
      uid.codeUnits.map((c) => c.toRadixString(16).padLeft(4, '0')).join();

  static List<String> _names(String uid) {
    final s = _suffix(uid);
    return ['readings_$s', 'appliances_$s', 'user_$s'];
  }

  Future<Box<T>?> _openBox<T>(String name) async {
    try {
      return await Hive.openBox<T>(name);
    } catch (e) {
      // الملف بايظ (مثلاً التطبيق اتقفل في نص الكتابة): بنمسحه ونبدأ من جديد
      // لأن الكاش ممكن يتعاد بناؤه من Firestore.
      debugPrint('LocalCache: failed to open $name, resetting. $e');
      try {
        await Hive.deleteBoxFromDisk(name);
        return await Hive.openBox<T>(name);
      } catch (e2) {
        debugPrint('LocalCache: giving up on $name. $e2');
        return null;
      }
    }
  }

  Future<void> _closeInternal() async {
    final boxes = <Box<dynamic>?>[_readings, _appliances, _user];
    _uid = null;
    _readings = null;
    _appliances = null;
    _user = null;
    for (final box in boxes) {
      try {
        if (box != null && box.isOpen) await box.close();
      } catch (_) {}
    }
  }

  /// بتفتح boxes المستخدم [uid] (وبتقفل boxes أي مستخدم تاني مفتوح)
  Future<void> open(String uid) => _synchronized(() async {
    if (_uid == uid) return;
    await _closeInternal();
    LocalPrefs.registerAdapters();
    final names = _names(uid);
    _readings = await _openBox<MeterRecord>(names[0]);
    _appliances = await _openBox<ApplianceItem>(names[1]);
    _user = await _openBox<dynamic>(names[2]);
    _uid = uid;
  });

  /// بتقفل الـ boxes (من غير ما تمسح الملفات). بتتنادى عند تسجيل الخروج.
  Future<void> close() => _synchronized(_closeInternal);

  /// بتمسح كل boxes المستخدم من القرص (عند حذف الحساب)
  Future<void> deleteForUser(String uid) => _synchronized(() async {
    if (_uid == uid) await _closeInternal();
    for (final name in _names(uid)) {
      try {
        await Hive.deleteBoxFromDisk(name);
      } catch (e) {
        debugPrint('LocalCache: failed to delete $name. $e');
      }
    }
  });

  /// بتقرا اللي في الكاش للمستخدم [uid]. بترجّع null لو الـ boxes مش مفتوحة
  /// لنفس المستخدم (احتياط عشان بيانات مستخدم متظهرش لمستخدم تاني).
  CachedUserData? read(String uid) {
    if (_uid != uid) return null;
    final readings = _readings;
    final appliances = _appliances;
    final user = _user;
    if (readings == null || appliances == null || user == null) return null;
    try {
      final records = readings.values.toList()
        ..sort((a, b) => b.date.compareTo(a.date)); // الأحدث أولاً
      final apps = appliances.values.toList()
        ..sort((a, b) => a.id.compareTo(b.id)); // بترتيب الإضافة
      final budget = user.get(_budgetKey);
      final settings = user.get(_settingsKey);
      return CachedUserData(
        monthlyBudget: budget is num ? budget.toDouble() : null,
        settings: settings is UserSettings ? settings : null,
        records: records,
        appliances: apps,
      );
    } catch (e) {
      debugPrint('LocalCache: failed to read. $e');
      return null;
    }
  }

  Future<void> saveUser(
    String uid, {
    required double monthlyBudget,
    required UserSettings settings,
  }) => _synchronized(() async {
    final box = _user;
    if (_uid != uid || box == null || !box.isOpen) return;
    try {
      await box.put(_budgetKey, monthlyBudget);
      await box.put(_settingsKey, settings);
    } catch (e) {
      debugPrint('LocalCache: failed to save user doc. $e');
    }
  });

  Future<void> saveRecords(String uid, List<MeterRecord> records) =>
      _synchronized(() async {
        final box = _readings;
        if (_uid != uid || box == null || !box.isOpen) return;
        try {
          final keep = records.map((r) => r.id).toSet();
          final stale = box.keys.where((k) => !keep.contains(k)).toList();
          await box.deleteAll(stale);
          await box.putAll({for (final r in records) r.id: r});
        } catch (e) {
          debugPrint('LocalCache: failed to save readings. $e');
        }
      });

  Future<void> saveAppliances(String uid, List<ApplianceItem> items) =>
      _synchronized(() async {
        final box = _appliances;
        if (_uid != uid || box == null || !box.isOpen) return;
        try {
          final keep = items.map((a) => a.id).toSet();
          final stale = box.keys.where((k) => !keep.contains(k)).toList();
          await box.deleteAll(stale);
          await box.putAll({for (final a in items) a.id: a});
        } catch (e) {
          debugPrint('LocalCache: failed to save appliances. $e');
        }
      });
}