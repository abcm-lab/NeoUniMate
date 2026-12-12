import 'package:flutter/material.dart';

import 'db/app_db.dart';

/// تنظیمات سراسری برنامه. هر صفحه‌ای که به آن گوش بدهد،
/// با تغییر تنظیمات فوراً دوباره ساخته می‌شود (رفع باگ نسخه ۰.۳).
class AppSettings extends ChangeNotifier {
  // ---- ظاهر (نسخه ۰.۱۲) ----
  String themeBase = 'dark'; // 'dark' | 'light' | 'paper'
  int accent = 0; // اندیس رنگ تم (۰ تا ۷)
  String? bgImagePath; // عکس شخصی پس‌زمینه (کپی داخل پوشه برنامه)
  double bgDim = .45; // شدت پوشش مات روی عکس (۰ تا ۰٫۸۵)
  String splashStyle = 'orbit'; // orbit | beam | assemble | unfold | particles
  bool get isPaper => themeBase == 'paper';

  /// سازگاری با کد قبلی: حالت روشن/تاریک از روی پایه
  ThemeMode get themeMode =>
      themeBase == 'dark' ? ThemeMode.dark : ThemeMode.light;

  /// اطلاعات شخصی (بخش اول تنظیمات) با کلیدهای «profile.*»
  static const profileFields = {
    'name': 'نام کامل',
    'major': 'رشته',
    'uni': 'دانشگاه',
    'phone': 'تلفن',
    'email': 'ایمیل',
    'address': 'آدرس',
    'birth': 'سال تولد',
  };
  Map<String, String> profile = {};
  bool remindersOn = true;
  int assignHours = 24; // چند ساعت قبل از مهلت تکلیف
  int examHours = 24; // چند ساعت قبل از امتحان
  int classMinutes = 15; // چند دقیقه قبل از کلاس (۰ = خاموش)

  /// بخش‌های صفحه خانه: ترتیب و پنهان‌ها
  static const dashSections = {
    'stats': 'کاشی‌های آمار',
    'study': 'مطالعه امروز',
    'todos': 'کارهای امروز',
    'week': 'بار کاری هفته',
    'classes': 'کلاس‌های امروز',
    'deadlines': 'مهلت‌های نزدیک',
    'exams': 'امتحان‌های پیش رو',
    'notes': 'یادداشت‌ها',
  };
  List<String> dashOrder = dashSections.keys.toList();
  Set<String> dashHidden = {};

  // ---- تنظیمات هر تب (نسخه ۰.۱۱) ----
  int courseSort = 0; // ۰ ترتیب ثبت، ۱ نام، ۲ واحد
  bool courseShowAbsence = true;
  int scheduleView = 0; // ۰ هفتگی، ۱ تقویم ماهانه
  bool scheduleHideFriday = false;
  bool toolsCompact = false; // نمایش فشرده ابزارها
  int autoBackup = 2; // ۰ خاموش، ۱ روزانه، ۲ هفتگی
  List<String> recentTools = []; // آخرین ابزارهای باز شده

  /// قفل برنامه (هش رمز؛ خالی = بدون قفل)
  String lockHash = '';
  bool get lockOn => lockHash.isNotEmpty;

  Future<void> load() async {
    final db = AppDb.instance;
    // پایه تم؛ اگر هنوز ذخیره نشده، از حالت قدیمی (روشن/تاریک) می‌سازیم
    final base = await db.getSetting('theme_base');
    if (base != null && ['dark', 'light', 'paper'].contains(base)) {
      themeBase = base;
    } else {
      themeBase = (await db.getSetting('theme')) == 'light' ? 'light' : 'dark';
    }
    // رنگ تم: کلید جدید ۸رنگی؛ اگر نبود، رنگ ۶تایی قدیم را نزدیک‌ترین می‌کنیم
    final a8 = int.tryParse(await db.getSetting('accent8') ?? '');
    if (a8 != null) {
      accent = a8.clamp(0, 7);
    } else {
      final old = int.tryParse(await db.getSetting('accent') ?? '') ?? 1;
      accent = const [7, 0, 4, 2, 1, 7][old.clamp(0, 5)];
    }
    final bg = await db.getSetting('bg_image') ?? '';
    bgImagePath = bg.isEmpty ? null : bg;
    bgDim = double.tryParse(await db.getSetting('bg_dim') ?? '') ?? .45;
    final sp = await db.getSetting('splash_style') ?? '';
    splashStyle = splashStyles.contains(sp) ? sp : 'orbit';
    profile = {
      for (final k in profileFields.keys)
        k: await db.getSetting('profile.$k') ?? '',
    };
    remindersOn = (await db.getSetting('rem_on') ?? '1') == '1';
    assignHours = int.tryParse(await db.getSetting('rem_assign') ?? '') ?? 24;
    examHours = int.tryParse(await db.getSetting('rem_exam') ?? '') ?? 24;
    classMinutes = int.tryParse(await db.getSetting('rem_class') ?? '') ?? 15;
    final order = (await db.getSetting('dash_order') ?? '')
        .split(',')
        .where(dashSections.containsKey)
        .toList();
    // بخش‌های تازه‌اضافه‌شده آخر فهرست می‌آیند
    dashOrder = [
      ...order,
      ...dashSections.keys.where((k) => !order.contains(k))
    ];
    dashHidden = (await db.getSetting('dash_hidden') ?? '')
        .split(',')
        .where(dashSections.containsKey)
        .toSet();
    lockHash = await db.getSetting('lock_hash') ?? '';
    courseSort = int.tryParse(await db.getSetting('course_sort') ?? '') ?? 0;
    courseShowAbsence = (await db.getSetting('course_abs') ?? '1') == '1';
    scheduleView = int.tryParse(await db.getSetting('sched_view') ?? '') ?? 0;
    scheduleHideFriday = (await db.getSetting('sched_nofri') ?? '0') == '1';
    toolsCompact = (await db.getSetting('tools_compact') ?? '0') == '1';
    autoBackup = int.tryParse(await db.getSetting('auto_backup') ?? '') ?? 2;
    recentTools = (await db.getSetting('recent_tools') ?? '')
        .split(',')
        .where((e) => e.isNotEmpty)
        .toList();
    notifyListeners(); // بعد از بازگردانی پشتیبان هم ظاهر به‌روز شود
  }

  /// ذخیره یک تنظیم ساده و به‌روزرسانی صفحه‌ها
  void setPref(String key, Object value) {
    switch (key) {
      case 'course_sort':
        courseSort = value as int;
      case 'course_abs':
        courseShowAbsence = value as bool;
      case 'sched_view':
        scheduleView = value as int;
      case 'sched_nofri':
        scheduleHideFriday = value as bool;
      case 'tools_compact':
        toolsCompact = value as bool;
      case 'auto_backup':
        autoBackup = value as int;
    }
    notifyListeners();
    AppDb.instance.setSetting(
        key, value is bool ? (value ? '1' : '0') : value.toString());
  }

  /// ثبت ابزاری که الان باز شد (برای «ابزارهای اخیر» در خانه)
  void touchTool(String id) {
    recentTools = [id, ...recentTools.where((e) => e != id)].take(8).toList();
    AppDb.instance.setSetting('recent_tools', recentTools.join(','));
    notifyListeners();
  }

  void setDashboard({List<String>? order, Set<String>? hidden}) {
    if (order != null) dashOrder = order;
    if (hidden != null) dashHidden = hidden;
    notifyListeners();
    AppDb.instance.setSetting('dash_order', dashOrder.join(','));
    AppDb.instance.setSetting('dash_hidden', dashHidden.join(','));
  }

  void setLockHash(String h) {
    lockHash = h;
    notifyListeners();
    AppDb.instance.setSetting('lock_hash', h);
  }

  /// سازگاری با کد قبلی
  void setThemeMode(ThemeMode m) =>
      setThemeBase(m == ThemeMode.light ? 'light' : 'dark');

  void setThemeBase(String b) {
    themeBase = b;
    notifyListeners();
    AppDb.instance.setSetting('theme_base', b);
  }

  void setAccent(int i) {
    accent = i.clamp(0, 7);
    notifyListeners();
    AppDb.instance.setSetting('accent8', '$accent');
  }

  /// مسیر عکس پس‌زمینه (null = حذف)
  void setBgImage(String? path) {
    bgImagePath = path;
    notifyListeners();
    AppDb.instance.setSetting('bg_image', path ?? '');
  }

  void setBgDim(double v, {bool save = true}) {
    bgDim = v.clamp(0.0, .85);
    notifyListeners();
    if (save) AppDb.instance.setSetting('bg_dim', bgDim.toStringAsFixed(2));
  }

  void setSplashStyle(String s) {
    splashStyle = s;
    notifyListeners();
    AppDb.instance.setSetting('splash_style', s);
  }

  void setProfile(String key, String value) {
    profile[key] = value.trim();
    notifyListeners();
    AppDb.instance.setSetting('profile.$key', value.trim());
  }

  /// تنظیمات یادآور
  void setReminders({bool? on, int? assign, int? exam, int? cls}) {
    if (on != null) remindersOn = on;
    if (assign != null) assignHours = assign;
    if (exam != null) examHours = exam;
    if (cls != null) classMinutes = cls;
    notifyListeners();
    final db = AppDb.instance;
    db.setSetting('rem_on', remindersOn ? '1' : '0');
    db.setSetting('rem_assign', '$assignHours');
    db.setSetting('rem_exam', '$examHours');
    db.setSetting('rem_class', '$classMinutes');
  }
}

/// پنج سبک انیمیشن ورود
const splashStyles = ['orbit', 'beam', 'assemble', 'unfold', 'particles'];
const splashStyleNames = {
  'orbit': 'مداری',
  'beam': 'پرتو نوری',
  'assemble': 'مونتاژ سه‌بعدی',
  'unfold': 'گشودگی',
  'particles': 'ذرات نور',
};

/// یک نمونه برای کل برنامه
final appSettings = AppSettings();
