// مناسبت‌ها و تعطیلات رسمی (۱۱۶ رویداد افزونه Taqvim) و پیدا کردن مناسبت‌های هر روز.
// هر رویداد روی یکی از سه گاه‌شماری تعریف شده و هر سال تکرار می‌شود.

import 'astro.dart';
import 'calendars.dart';

part 'events_data.dart';

/// d ویژه: آخرین روز ماه
const int dLast = -1;

/// d ویژه: آخرین جمعه ماه
const int dLastFri = -2;

/// یک مناسبت
class TvEvent {
  final String id;
  final List<String> sets; // 'shia' | 'iran' | 'gregorian' | 'custom'
  final Cal cal;
  final int m, d; // d می‌تواند dLast یا dLastFri باشد
  final String fa, en;
  final String kind; // religious | national | ancient | cultural | world | custom
  final int off; // جابه‌جایی روز (مثلاً شب قدر = شب قبل → -1)
  final List<String>? hol; // مجموعه‌هایی که این روز را تعطیل می‌کنند
  final int? y; // اگر داده شود فقط همان سال (یادآور یک‌باره)
  const TvEvent(this.id, this.sets, this.cal, this.m, this.d, this.fa, this.en,
      this.kind,
      {this.off = 0, this.hol, this.y});

  bool get isHoliday => hol != null && hol!.isNotEmpty;
}

/// نام و رنگ هر نوع مناسبت (مطابق ماکاپ)
class TvKind {
  final String fa;
  final int color; // رنگ ARGB (در UI با Color(color) بساز)
  const TvKind(this.fa, this.color);
}

const Map<String, TvKind> tvKinds = {
  'religious': TvKind('مذهبی', 0xFF34D399),
  'national': TvKind('ملی', 0xFF60A5FA),
  'ancient': TvKind('کهن', 0xFFF59E0B),
  'cultural': TvKind('فرهنگی', 0xFFF472B6),
  'world': TvKind('جهانی', 0xFFA855F7),
  'custom': TvKind('سفارشی', 0xFF22D3EE),
};
const int holidayColor = 0xFFF87171;
TvKind kindOf(String k) => tvKinds[k] ?? tvKinds['custom']!;

/// مجموعه‌های فعال (پیش‌فرض همه)
const Set<String> allEventSets = {'shia', 'iran', 'gregorian', 'custom'};

/// یک مناسبت روی یک روز مشخص
class DayEvent {
  final TvEvent event;
  final bool holiday;
  const DayEvent(this.event, this.holiday);
}

/// مناسبت‌های روز dn (برگردان eventsOn)
List<DayEvent> eventsOn(TaqvimEngine engine, int dn,
    {List<TvEvent> events = tvEvents, Set<String> sets = allEventSets}) {
  final cache = <String, (DateParts, int, int)>{};
  (DateParts, int, int) parts(Cal cal, int x) {
    return cache.putIfAbsent('${cal.index}:$x', () {
      final p = engine.toParts(cal, x);
      return (p, engine.monthLength(cal, p.y, p.m), weekdayOf(x));
    });
  }

  final out = <DayEvent>[];
  for (final e in events) {
    if (!e.sets.any(sets.contains)) continue;
    final (p, len, wd) = parts(e.cal, dn - e.off);
    if (p.m != e.m) continue;
    if (e.y != null && p.y != e.y) continue;
    final bool ok;
    if (e.d == dLast) {
      ok = p.d == len;
    } else if (e.d == dLastFri) {
      ok = wd == 5 && p.d + 7 > len;
    } else {
      ok = p.d == e.d;
    }
    if (!ok) continue;
    final holiday = e.hol?.any(sets.contains) ?? false;
    out.add(DayEvent(e, holiday));
  }
  return out;
}
