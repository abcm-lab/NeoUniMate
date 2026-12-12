import 'dart:async';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../db/app_db.dart';
import '../settings.dart';
import '../tools/daily_reminders.dart';
import '../utils/fa.dart';

/// یادآورها: تکلیف، امتحان، کلاس و پایان پومودورو.
/// هر بار داده‌ها تغییر کند، همه یادآورها پاک و از نو تنظیم می‌شوند (ساده و مطمئن).
class Reminders {
  Reminders._();
  static final instance = Reminders._();

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;
  Timer? _debounce;

  static const pomodoroId = 900000;

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'unimate_reminders',
      'یادآورها',
      channelDescription: 'یادآور تکلیف، امتحان و کلاس',
      importance: Importance.high,
      priority: Priority.high,
    ),
  );

  Future<void> init() async {
    if (_ready) return;
    tzdata.initializeTimeZones();
    await _plugin.initialize(const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher')));
    _ready = true;
    // هر تغییری در دیتابیس → تنظیم دوباره (با کمی تأخیر)
    AppDb.onChanged = refreshSoon;
    appSettings.addListener(refreshSoon);
  }

  /// اجازه نمایش اعلان (برای اندروید ۱۳ به بعد؛ روی ۱۲ همیشه true)
  Future<bool> askPermission() async {
    final a = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    return await a?.requestNotificationsPermission() ?? true;
  }

  void refreshSoon() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(seconds: 1), refresh);
  }

  tz.TZDateTime _tz(DateTime d) => tz.TZDateTime.from(d.toUtc(), tz.UTC);

  Future<void> _at(int id, DateTime when, String title, String body,
      {DateTimeComponents? repeat}) async {
    if (when.isBefore(DateTime.now()) && repeat == null) return;
    try {
      await _plugin.zonedSchedule(id, title, body, _tz(when), _details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
          matchDateTimeComponents: repeat);
    } catch (_) {
      // اگر گوشی اجازه ندهد، برنامه نباید خراب شود
    }
  }

  /// همه یادآورها را از نو می‌سازد
  Future<void> refresh() async {
    if (!_ready) return;
    // یادآور پومودورو را نگه می‌داریم؛ بقیه پاک می‌شوند
    final pending = await _plugin.pendingNotificationRequests();
    for (final p in pending) {
      if (p.id != pomodoroId) await _plugin.cancel(p.id);
    }
    final s = appSettings;
    if (!s.remindersOn) return;
    // یادآور شب کارها و هزینه‌های ثابت (v0.12)
    await scheduleDailyExtras(_at);
    final db = AppDb.instance;
    final term = await db.activeTerm();
    if (term == null) return;

    // تکالیف انجام‌نشده
    for (final w in await db.assignmentsOfTerm(term.id!)) {
      final a = w.item;
      if (a.done) continue;
      await _at(
          100000 + a.id!,
          a.deadline.subtract(Duration(hours: s.assignHours)),
          '📝 تکلیف: ${a.title}',
          '${w.course.name} • مهلت ${countdownFrom(a.deadline, s.assignHours)}');
    }
    // امتحان‌ها
    for (final w in await db.examsOfTerm(term.id!)) {
      final e = w.item;
      await _at(
          200000 + e.id!,
          e.date.subtract(Duration(hours: s.examHours)),
          '📚 امتحان ${e.type} ${w.course.name}',
          '${countdownFrom(e.date, s.examHours)}${e.place == null || e.place!.isEmpty ? '' : ' • ${e.place}'}');
    }
    // کلاس‌ها (هر هفته تکرار می‌شود)
    if (s.classMinutes > 0) {
      for (final v in await db.sessionsOfTerm(term.id!)) {
        final ses = v.session;
        final now = DateTime.now();
        // روز هفته دارت: دوشنبه=۱ ... یکشنبه=۷ ؛ ما: شنبه=۰
        final dartWd = ((ses.weekday + 5) % 7) + 1;
        var d = DateTime(now.year, now.month, now.day)
            .add(Duration(minutes: ses.startMin - s.classMinutes));
        while (d.weekday != dartWd || d.isBefore(now)) {
          d = d.add(const Duration(days: 1));
        }
        await _at(300000 + ses.id!, d, '🎓 کلاس ${v.course.name}',
            '${faNum(s.classMinutes)} دقیقه دیگر • ساعت ${minutesToText(ses.startMin)}',
            repeat: DateTimeComponents.dayOfWeekAndTime);
      }
    }
  }

  /// اعلان پایان پومودورو (حتی اگر برنامه بسته باشد)
  Future<void> schedulePomodoro(DateTime end, bool focus) async {
    if (!_ready) return;
    await _plugin.cancel(pomodoroId);
    await _at(pomodoroId, end, focus ? '⏰ تمرکز تمام شد' : '⏰ استراحت تمام شد',
        focus ? 'آفرین! وقت استراحته ☕' : 'بریم سراغ تمرکز 💪');
  }

  /// اعلان پایان تایمر معکوس
  static const timerId = 900001;
  Future<void> scheduleTimer(DateTime end, String label) async {
    if (!_ready) return;
    await _plugin.cancel(timerId);
    await _at(timerId, end, '⏰ زمان تمام شد',
        label.isEmpty ? 'تایمر NeoUniMate' : label);
  }

  Future<void> cancelTimer() async {
    if (_ready) await _plugin.cancel(timerId);
  }

  Future<void> cancelPomodoro() async {
    if (_ready) await _plugin.cancel(pomodoroId);
  }

  /// یک اعلان آزمایشی فوری
  Future<void> test() async {
    if (!_ready) return;
    await _plugin.show(1, 'NeoUniMate', 'یادآورها روشن هستند ✅', _details);
  }
}

/// متن «۱ روز دیگر» / «۳ ساعت دیگر»
String countdownFrom(DateTime target, int hours) =>
    hours >= 24 && hours % 24 == 0
        ? '${faNum(hours ~/ 24)} روز دیگر'
        : '${faNum(hours)} ساعت دیگر';
