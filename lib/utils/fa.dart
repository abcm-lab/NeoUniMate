import 'package:shamsi_date/shamsi_date.dart';

/// روزهای هفته به ترتیب ایرانی: ۰ = شنبه ... ۶ = جمعه
const weekDays = [
  'شنبه',
  'یکشنبه',
  'دوشنبه',
  'سه‌شنبه',
  'چهارشنبه',
  'پنجشنبه',
  'جمعه',
];

/// تبدیل DateTime.weekday (دوشنبه=۱ ... یکشنبه=۷) به اندیس ایرانی (شنبه=۰)
int faWeekdayIndex(DateTime d) => (d.weekday + 1) % 7;

const _faDigits = ['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];

/// تبدیل اعداد انگلیسی به فارسی
String faNum(Object v) {
  final s = v.toString();
  final b = StringBuffer();
  for (final ch in s.split('')) {
    final i = int.tryParse(ch);
    b.write(i == null ? ch : _faDigits[i]);
  }
  return b.toString();
}

/// دقیقه از نیمه‌شب → «۰۸:۳۰»
String minutesToText(int m) {
  final h = (m ~/ 60).toString().padLeft(2, '0');
  final mm = (m % 60).toString().padLeft(2, '0');
  return faNum('$h:$mm');
}

/// تاریخ شمسی کوتاه: ۱۴۰۵/۱۱/۰۱
String jalaliShort(DateTime d) {
  final j = Jalali.fromDateTime(d);
  final m = j.month.toString().padLeft(2, '0');
  final day = j.day.toString().padLeft(2, '0');
  return faNum('${j.year}/$m/$day');
}

/// تاریخ شمسی کامل: شنبه ۱۴ آذر ۱۴۰۵
String jalaliLong(DateTime d) {
  final f = Jalali.fromDateTime(d).formatter;
  return '${f.wN} ${faNum(f.d)} ${f.mN} ${faNum(f.yyyy)}';
}

/// تاریخ شمسی + ساعت: ۱۴۰۵/۱۱/۰۱ • ۰۸:۳۰
String jalaliWithTime(DateTime d) =>
    '${jalaliShort(d)} • ${minutesToText(d.hour * 60 + d.minute)}';

/// فاصله تا یک زمان به زبان ساده: «۳ روز دیگر»، «امروز»، «۲ روز گذشته»
String countdown(DateTime target) {
  final now = DateTime.now();
  final a = DateTime(now.year, now.month, now.day);
  final b = DateTime(target.year, target.month, target.day);
  final days = b.difference(a).inDays;
  if (days == 0) {
    final h = target.difference(now).inHours;
    if (target.isBefore(now)) return 'امروز (گذشته)';
    return h <= 0 ? 'کمتر از یک ساعت' : 'امروز، ${faNum(h)} ساعت دیگر';
  }
  if (days == 1) return 'فردا';
  if (days > 0) return '${faNum(days)} روز دیگر';
  return '${faNum(-days)} روز گذشته';
}

/// معدل وزنی: جمع(نمره × واحد) ÷ جمع واحدها
double? weightedAverage(Iterable<({double? grade, int units})> items) {
  var sum = 0.0;
  var units = 0;
  for (final i in items) {
    if (i.grade == null || i.units <= 0) continue;
    sum += i.grade! * i.units;
    units += i.units;
  }
  return units == 0 ? null : sum / units;
}

String faDouble(double v) => faNum(v.toStringAsFixed(2));
