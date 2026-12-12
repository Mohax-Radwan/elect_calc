import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import '../core/period_calculator.dart';
import '../models/app_models.dart';

/// الإشعارات المحلية: تذكير بتسجيل القراءة + تنبيه الشريحة.
///
/// التذكيرات بتتجدول كمجموعة إشعارات لمرة واحدة (أسبوعي + نهاية الدورة) لـ 8
/// أسابيع قدّام، وبتتعاد جدولتها كل ما التطبيق يفتح أو الإعدادات تتغيّر.
/// كده مش محتاجين نعرف المنطقة الزمنية للجهاز: بنحوّل الوقت المحلي للحظة
/// مطلقة (UTC) والنظام بيشغّل الإشعار في اللحظة دي بالظبط.
class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  // ----- ثوابت -----
  static const int _tierNotificationId = 1;
  static const int _reminderBaseId = 100;
  static const int _maxReminders = 20; // ids من 100 لـ 119

  /// ساعة التذكير (بتوقيت الجهاز)
  static const int _reminderHour = 20;

  /// عدد الأسابيع اللي بنجدولها قدّام
  static const int _weeklyCount = 8;

  static const String _appTitle = 'حاسبة الكهرباء';

  static const NotificationDetails _reminderDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      'reading_reminders',
      'تذكير تسجيل القراءة',
      channelDescription: 'تذكير دوري بتسجيل قراءة العداد',
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
    ),
    iOS: DarwinNotificationDetails(),
  );

  static const NotificationDetails _tierDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      'tier_alerts',
      'تنبيهات الشريحة',
      channelDescription: 'تنبيه لما تقرب من الانتقال لشريحة أعلى',
      importance: Importance.high,
      priority: Priority.high,
    ),
    iOS: DarwinNotificationDetails(),
  );

  /// بتتنادى مرة واحدة عند بداية التطبيق
  Future<void> init() async {
    if (_initialized) return;
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    // الإذن بنطلبه لما نحتاجه (مش عند التهيئة)
    const darwin = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    await _plugin.initialize(
      settings: const InitializationSettings(android: android, iOS: darwin),
    );
    _initialized = true;
  }

  /// بتطلب إذن الإشعارات (أندرويد 13+ وiOS). بترجّع true لو اتمنح.
  Future<bool> requestPermission() async {
    try {
      await init();
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (android != null) {
        return await android.requestNotificationsPermission() ?? false;
      }
      final ios = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      if (ios != null) {
        return await ios.requestPermissions(
              alert: true,
              badge: true,
              sound: true,
            ) ??
            false;
      }
    } catch (_) {}
    return false;
  }

  /// بتلغي كل الإشعارات (المجدولة والظاهرة). بتتنادى عند تسجيل الخروج.
  Future<void> cancelAll() async {
    try {
      await init();
      await _plugin.cancelAll();
    } catch (_) {}
  }

  Future<void> _cancelReminders() async {
    for (var i = 0; i < _maxReminders; i++) {
      await _plugin.cancel(id: _reminderBaseId + i);
    }
  }

  /// بتلغي التذكيرات القديمة وتجدولها من جديد حسب [settings].
  /// وبتطلب إذن الإشعارات لو تذكير القراءة أو تنبيه الشريحة شغّال.
  Future<void> syncReminders({
    required UserSettings settings,
    required DateTime now,
  }) async {
    try {
      await init();
      await _cancelReminders();

      if (settings.reminderEnabled || settings.alertTierEnabled) {
        await requestPermission();
      }
      if (!settings.reminderEnabled) return;

      var id = _reminderBaseId;
      for (final r in _reminderPlan(settings, now)) {
        await _plugin.zonedSchedule(
          id: id++,
          title: _appTitle,
          body: r.body,
          // اللحظة المطلقة (UTC) المقابلة للوقت المحلي
          scheduledDate: tz.TZDateTime.from(r.when, tz.UTC),
          notificationDetails: _reminderDetails,
          // inexact عشان منحتاجش إذن المنبهات الدقيقة (التذكير مش حساس للدقيقة)
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
      }
    } catch (_) {
      // أي خطأ في الإشعارات مينفعش يعطّل التطبيق
    }
  }

  /// إشعار تنبيه الشريحة (بيتعرض فورًا). نفس الـ id عشان الجديد يستبدل القديم.
  Future<void> showTierAlert(TierAlert alert) async {
    try {
      await init();
      await _plugin.show(
        id: _tierNotificationId,
        title: 'قربت من الشريحة الأعلى',
        body: alert.message,
        notificationDetails: _tierDetails,
      );
    } catch (_) {}
  }

  // ---------------------------------------------------------------
  // خطة التذكيرات
  // ---------------------------------------------------------------

  /// أسبوعي كل 7 أيام الساعة 8 مساءً لـ 8 أسابيع، وفي آخر يوم من الدورة
  /// الحالية والجاية (ولو الاتنين في نفس اليوم بنعرض رسالة نهاية الدورة).
  List<_Reminder> _reminderPlan(UserSettings settings, DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    DateTime at(DateTime d) => DateTime(d.year, d.month, d.day, _reminderHour);

    final cycleDay = settings.billingCycleDay;
    final start = PeriodCalculator.periodStartFor(today, cycleDay);
    final next = PeriodCalculator.nextPeriodStart(start, cycleDay);
    final afterNext = PeriodCalculator.nextPeriodStart(next, cycleDay);

    DateTime lastDayBefore(DateTime d) => DateTime(d.year, d.month, d.day - 1);

    final byDay = <DateTime, String>{};

    for (final end in [lastDayBefore(next), lastDayBefore(afterNext)]) {
      if (at(end).isAfter(now)) {
        byDay[end] = 'خلصت دورة الحساب النهارده، سجّل قراءة العداد دلوقتي';
      }
    }

    var d = at(today).isAfter(now)
        ? today
        : DateTime(today.year, today.month, today.day + 1);
    for (var i = 0; i < _weeklyCount; i++) {
      byDay.putIfAbsent(d, () => 'وقت تسجيل قراءة العداد عشان أرقامك تفضل دقيقة');
      d = DateTime(d.year, d.month, d.day + 7);
    }

    final days = byDay.keys.toList()..sort();
    return [for (final day in days) _Reminder(at(day), byDay[day]!)];
  }
}

class _Reminder {
  final DateTime when;
  final String body;

  const _Reminder(this.when, this.body);
}