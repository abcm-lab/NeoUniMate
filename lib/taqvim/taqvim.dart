// درگاه اصلی موتور تقویم Taqvim برای صفحه‌های برنامه.
// فقط همین فایل را import کن: همه گاه‌شماری‌ها، مناسبت‌ها، اوقات شرعی، ماه و متن‌ها.
// موتور یک نمونه مشترک دارد (Taqvim.I) و نتیجه‌ها را برای سرعت روی A02s کش می‌کند.

import 'astro.dart';
import 'calendars.dart';
import 'events.dart';
import 'moon.dart';
import 'prayer.dart';
import 'texts.dart';

export 'astro.dart' show DateParts, gregToDN, dnToGreg, weekdayOf, dnOfDate, dateOfDn;
export 'calendars.dart';
export 'events.dart';
export 'moon.dart';
export 'prayer.dart';
export 'texts.dart';

/// همه تاریخ‌های یک روز
class TvAll {
  final DateParts jalali, hijri, gregorian;
  const TvAll(this.jalali, this.hijri, this.gregorian);
}

/// یک خانه از جدول ماه
class TvCell {
  final int dn;
  final DateParts parts;
  final bool other; // متعلق به ماه قبل/بعد
  const TvCell(this.dn, this.parts, this.other);
}

class Taqvim {
  Taqvim._();
  static final Taqvim I = Taqvim._();

  /// تنظیمات مطابق افزونه: شمسی نجومی، قمری رسمی ایران
  final TaqvimEngine engine = TaqvimEngine();

  // کش کوچک مناسبت‌ها و قمر در عقرب (محاسبه ماه سنگین است)
  final Map<int, List<DayEvent>> _evCache = {};
  final Map<int, ScorpioInfo> _scCache = {};

  int todayDN([DateTime? now]) => dnOfDate(now ?? DateTime.now());
  DateParts parts(Cal cal, int dn) => engine.toParts(cal, dn);
  DateParts jalali(int dn) => engine.jalali.fromDN(dn);
  DateParts hijri(int dn) => engine.hijri.fromDN(dn);
  DateParts greg(int dn) => dnToGreg(dn);
  TvAll all(int dn) => TvAll(jalali(dn), hijri(dn), greg(dn));
  int toDN(Cal cal, int y, int m, int d) => engine.toDN(cal, y, m, d);
  int monthLength(Cal cal, int y, int m) => engine.monthLength(cal, y, m);
  bool isValid(Cal cal, int y, int m, int d) => engine.isValid(cal, y, m, d);

  /// روز هفته موتور (۰ = یکشنبه)
  int weekday(int dn) => weekdayOf(dn);

  /// اندیس ایرانی روز هفته (۰ = شنبه ... ۶ = جمعه)
  int faWeekday(int dn) => (weekdayOf(dn) + 1) % 7;
  String weekdayName(int dn) => weekdayFa[weekdayOf(dn)];

  List<DayEvent> events(int dn) {
    if (_evCache.length > 800) _evCache.clear();
    return _evCache.putIfAbsent(dn, () => eventsOn(engine, dn));
  }

  bool isHoliday(int dn) => weekdayOf(dn) == 5 || events(dn).any((e) => e.holiday);
  bool isOfficialHoliday(int dn) => events(dn).any((e) => e.holiday);

  ScorpioInfo scorpio(int dn) {
    if (_scCache.length > 400) _scCache.clear();
    return _scCache.putIfAbsent(dn, () => scorpioForDay(dn, tehranOffsetH));
  }

  MoonPhase moon(int dn) => moonPhaseForDay(dn);
  List<SeasonEvent> seasons(int dn) => engine.seasonsOn(dn);
  TvZikr zikr(int dn) => zikrOf(weekdayOf(dn));

  DayPrayers prayers(int dn, TvCity city, {String method = 'tehran', String asr = 'standard'}) =>
      dayPrayers(dn, city, method: method, asr: asr);
  double qibla(TvCity city) => qiblaBearing(city.lat, city.lon);

  /// جدول ماه: لیست هفته‌ها، هر هفته ۷ خانه. weekStart با اندیس موتور (۶ = شنبه)
  List<List<TvCell>> monthGrid(Cal cal, int y, int m, {int weekStart = 6}) {
    final first = toDN(cal, y, m, 1);
    final len = monthLength(cal, y, m);
    final lead = (weekdayOf(first) - weekStart + 7) % 7;
    final cells = <TvCell>[
      for (var i = 0; i < lead; i++) TvCell(first - lead + i, parts(cal, first - lead + i), true),
      for (var d = 0; d < len; d++) TvCell(first + d, parts(cal, first + d), false),
    ];
    while (cells.length % 7 != 0) {
      final dn = cells.last.dn + 1;
      cells.add(TvCell(dn, parts(cal, dn), true));
    }
    return [for (var i = 0; i < cells.length; i += 7) cells.sublist(i, i + 7)];
  }

  /// نام ماه در هر گاه‌شماری
  static String monthName(Cal cal, int m) => switch (cal) {
        Cal.jalali => jalaliMonthsFa[m - 1],
        Cal.hijri => hijriMonthsFa[m - 1],
        Cal.gregorian => gregMonthsFa[m - 1],
      };

  /// هفته ISO 8601 یک تاریخ میلادی
  static int isoWeek(int y, int m, int d) {
    final dn = gregToDN(y, m, d);
    final wd = (weekdayOf(dn) + 6) % 7; // ۰ = دوشنبه
    final thursday = dn - wd + 3;
    final ty = dnToGreg(thursday).y;
    return (thursday - gregToDN(ty, 1, 1)) ~/ 7 + 1;
  }
}
