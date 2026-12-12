// یادآورهای بخش روزانه و دخل و خرج (نسخه ۰.۱۲)
// این تابع از داخل سرویس یادآورها (Reminders.refresh) صدا زده می‌شود،
// پس هر بار یادآورها از نو ساخته شوند، این‌ها هم دوباره تنظیم می‌شوند.
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shamsi_date/shamsi_date.dart';

import '../db/app_db.dart';
import '../utils/fa.dart';

/// امضای تابع زمان‌بندی داخلی سرویس یادآورها
typedef ScheduleAt = Future<void> Function(
    int id, DateTime when, String title, String body,
    {DateTimeComponents? repeat});

/// کلید تنظیم یادآور شب (مثلاً 21:30؛ خالی = خاموش)
const nightReminderKey = 'daily.nightReminder';

/// شناسه‌ها: ۵۰۰۰۰۰ یادآور شب، ۶۰۰۰۰۰+ هزینه‌های ثابت
Future<void> scheduleDailyExtras(ScheduleAt at) async {
  final db = AppDb.instance;
  // یادآور شب: هر روز در ساعت انتخابی
  final night = await db.getSetting(nightReminderKey) ?? '';
  final p = night.split(':');
  if (p.length == 2) {
    final h = int.tryParse(p[0]), m = int.tryParse(p[1]);
    if (h != null && m != null) {
      final n = DateTime.now();
      var when = DateTime(n.year, n.month, n.day, h, m);
      if (when.isBefore(n)) when = when.add(const Duration(days: 1));
      await at(500000, when, '🌙 مرور کارهای امروز',
          'کارهای مانده را تیک بزن یا به فردا ببر؛ کیفیت امروز را هم ثبت کن.',
          repeat: DateTimeComponents.time);
    }
  }
  // هزینه‌های ثابت: ساعت ۹ صبح روز سررسید در ماه شمسی جاری یا بعدی
  final now = Jalali.now();
  final monthKey = '${now.year}-${now.month.toString().padLeft(2, '0')}';
  for (final f in await db.fixedCosts()) {
    if (!f.remind || f.id == null) continue;
    var j = Jalali(now.year, now.month, 1);
    // اگر این ماه پرداخت شده یا روزش گذشته، ماه بعد
    if (f.paidMonth == monthKey || f.day < now.day) {
      j = now.month == 12 ? Jalali(now.year + 1, 1, 1) : Jalali(now.year, now.month + 1, 1);
    }
    final d = f.day.clamp(1, j.monthLength);
    final g = Jalali(j.year, j.month, d).toDateTime();
    await at(600000 + f.id!, DateTime(g.year, g.month, g.day, 9),
        '🧾 سررسید ${f.title}', '${faNum(f.amount)} تومان — امروز پرداخت کن');
  }
}
