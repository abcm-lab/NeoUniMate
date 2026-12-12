// اوقات شرعی (۱۴ روش محاسبه)، نیمه‌شب شرعی، قبله و اختلاف ساعت شهرها — برگردان taqvim.js.
// زمان‌ها به صورت لحظه UTC محاسبه و سپس با اختلاف ساعت شهر (از جدول cities.dart) نمایش داده می‌شوند.

import 'dart:math' as math;

import 'astro.dart';
import 'cities.dart';

export 'cities.dart';

const kaabaLat = 21.422487, kaabaLon = 39.826206;
const prayerKeys = ['fajr', 'sunrise', 'dhuhr', 'asr', 'sunset', 'maghrib', 'isha', 'midnight'];

/// نام فارسی اوقات
const prayerNamesFa = {
  'fajr': 'اذان صبح',
  'sunrise': 'طلوع آفتاب',
  'dhuhr': 'اذان ظهر',
  'asr': 'عصر',
  'sunset': 'غروب آفتاب',
  'maghrib': 'اذان مغرب',
  'isha': 'عشاء',
  'midnight': 'نیمه‌شب شرعی',
};

/// تعریف یک روش محاسبه (زاویه‌ها به درجه، ishaMin = دقیقه بعد از مغرب)
class PrayerMethod {
  final String id, fa;
  final double? fajr, isha, maghribAngle, ishaMin;
  final String? midnight;
  final bool shia, iranConvention;
  const PrayerMethod(this.id, this.fa,
      {this.fajr,
      this.isha,
      this.maghribAngle,
      this.ishaMin,
      this.midnight,
      this.shia = false,
      this.iranConvention = false});
}

const List<PrayerMethod> prayerMethods = [
  PrayerMethod('tehran', 'مؤسسه ژئوفیزیک تهران',
      fajr: 17.7, isha: 14, maghribAngle: 4.5, midnight: 'jafari', shia: true, iranConvention: true),
  PrayerMethod('jafari', 'جعفری (قم)', fajr: 16, isha: 14, maghribAngle: 4, midnight: 'jafari', shia: true),
  PrayerMethod('mwl', 'اتحادیه جهانی مسلمانان (MWL)', fajr: 18, isha: 17),
  PrayerMethod('isna', 'ISNA آمریکای شمالی', fajr: 15, isha: 15),
  PrayerMethod('egypt', 'سازمان نقشه‌برداری مصر', fajr: 19.5, isha: 17.5),
  PrayerMethod('makkah', 'ام‌القری مکه', fajr: 18.5, ishaMin: 90),
  PrayerMethod('karachi', 'دانشگاه علوم اسلامی کراچی', fajr: 18, isha: 18),
  PrayerMethod('turkey', 'دیانت ترکیه', fajr: 18, isha: 17),
  PrayerMethod('kuwait', 'کویت', fajr: 18, isha: 17.5),
  PrayerMethod('qatar', 'قطر', fajr: 18, ishaMin: 90),
  PrayerMethod('dubai', 'دبی', fajr: 18.2, isha: 18.2),
  PrayerMethod('singapore', 'سنگاپور', fajr: 20, isha: 18),
  PrayerMethod('france', 'فرانسه (UOIF)', fajr: 12, isha: 12),
  PrayerMethod('russia', 'روسیه', fajr: 16, isha: 15),
];

PrayerMethod methodById(String? id) =>
    prayerMethods.firstWhere((m) => m.id == id, orElse: () => prayerMethods.first);

TvCity? cityById(String? id) {
  for (final c in tvCities) {
    if (c.id == id) return c;
  }
  return null;
}

List<TvCity> citiesOf(String cc) => tvCities.where((c) => c.cc == cc).toList();

/// اختلاف ساعت یک منطقه زمانی در لحظه utcMs (به ساعت) از جدول از پیش محاسبه‌شده
double tzOffsetHours(String tz, double utcMs) {
  final t = tzTable[tz];
  if (t == null) return 3.5;
  var q = t[0];
  final sec = utcMs / 1000;
  for (var i = 1; i + 1 < t.length; i += 2) {
    if (sec >= t[i]) {
      q = t[i + 1];
    } else {
      break;
    }
  }
  return q / 4;
}

/// محاسبه اوقات برای روز dn در مکان (lat, lon, tz ساعت).
/// asr: 'standard' یا 'hanafi'؛ highLat: 'auto' | 'none' | 'angle' | 'middle' | 'seventh'
Map<String, double?> prayerTimesJd(int dn, double lat, double lon, double tz,
    {String method = 'tehran', String asr = 'standard', String highLat = 'auto', String? midnight}) {
  final m = methodById(method);
  double? ev(int d, String kind, [double alt = -0.833]) => sunEvent(d, lat, lon, tz, kind, alt);
  const horizon = -0.833;
  final noon = ev(dn, 'noon');
  final sunrise = ev(dn, 'rise', horizon);
  final sunset = ev(dn, 'set', horizon);
  final nextSunrise = ev(dn + 1, 'rise', horizon);
  var fajr = ev(dn, 'rise', -m.fajr!);
  var nextFajr = ev(dn + 1, 'rise', -m.fajr!);
  final maghrib = m.maghribAngle != null ? ev(dn, 'set', -m.maghribAngle!) : sunset;
  var isha = m.ishaMin != null
      ? (maghrib == null ? null : maghrib + m.ishaMin! / 1440)
      : ev(dn, 'set', -m.isha!);
  double? asrT;
  if (noon != null) {
    final factor = asr == 'hanafi' ? 2 : 1;
    final dec = sunPosition(noon).dec;
    final alt = math.atan(1 / (factor + math.tan((lat - dec).abs() * rad))) * deg;
    asrT = ev(dn, 'set', alt);
  }
  var rule = highLat;
  if (rule == 'auto') rule = lat.abs() >= 48.5 ? 'angle' : 'none';
  if (rule != 'none' && sunset != null && nextSunrise != null) {
    final night = nextSunrise - sunset;
    double portion(double angle) =>
        rule == 'middle' ? 0.5 : rule == 'seventh' ? 1 / 7 : angle / 60;
    if (m.fajr != null) {
      final port = portion(m.fajr!) * night;
      final sr = sunrise;
      if (fajr == null || sr != null && sr - fajr > port) fajr = sr == null ? null : sr - port;
      if (nextFajr == null || nextSunrise - nextFajr > port) nextFajr = nextSunrise - port;
    }
    if (m.isha != null) {
      final port = portion(m.isha!) * night;
      if (isha == null || isha - sunset > port) isha = sunset + port;
    }
  }
  double? mid;
  if (sunset != null) {
    final mode = midnight ?? m.midnight ?? 'standard';
    final double? end = mode == 'jafari'
        ? (m.iranConvention && fajr != null ? fajr + 1 : nextFajr)
        : nextSunrise;
    if (end != null) mid = sunset + (end - sunset) / 2;
  }
  final dhuhr = m.iranConvention && sunrise != null && sunset != null ? (sunrise + sunset) / 2 : noon;
  return {
    'fajr': fajr,
    'sunrise': sunrise,
    'dhuhr': dhuhr,
    'asr': asrT,
    'sunset': sunset,
    'maghrib': maghrib,
    'isha': isha,
    'midnight': mid,
  };
}

/// اوقات یک روز برای یک شهر: لحظه‌های UTC گردشده به دقیقه + اختلاف ساعت آن روز
class DayPrayers {
  final Map<String, DateTime?> times; // UTC
  final double offset; // ساعت
  const DayPrayers(this.times, this.offset);

  /// دقیقه از نیمه‌شب محلی شهر (برای مقایسه با ساعت فعلی)
  int? minuteOf(String key) {
    final t = times[key];
    if (t == null) return null;
    final l = t.add(Duration(minutes: (offset * 60).round()));
    return l.hour * 60 + l.minute;
  }

  /// متن ساعت «۰۵:۱۲» (ارقام انگلیسی؛ برای فارسی faNum بزن)
  String text(String key, {bool hour12 = false}) => clockText(times[key], offset, hour12: hour12);
}

DayPrayers dayPrayers(int dn, TvCity city,
    {String method = 'tehran',
    String asr = 'standard',
    String highLat = 'auto',
    String? midnight = 'jafari',
    Map<String, int> adjust = const {}}) {
  // اختلاف ساعت شهر در ظهر همان روز (همان روش افزونه)
  final off = tzOffsetHours(city.tz, (dn + 0.5) * dayMs - 3.5 * 36e5);
  final raw = prayerTimesJd(dn, city.lat, city.lon, off,
      method: method, asr: asr, highLat: highLat, midnight: midnight);
  final out = <String, DateTime?>{};
  for (final k in prayerKeys) {
    final jd = raw[k];
    if (jd == null) {
      out[k] = null;
    } else {
      final ms = jsRound(msFromJd(jd) / 6e4) * 60000 + (adjust[k] ?? 0) * 60000;
      out[k] = DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);
    }
  }
  return DayPrayers(out, off);
}

/// متن ساعت یک لحظه با اختلاف ساعت داده‌شده
String clockText(DateTime? t, double offset, {bool hour12 = false}) {
  if (t == null) return '—';
  final d = t.add(Duration(minutes: (offset * 60).round()));
  var h = d.hour;
  final mm = d.minute.toString().padLeft(2, '0');
  if (!hour12) return '${h.toString().padLeft(2, '0')}:$mm';
  final suffix = h >= 12 ? 'PM' : 'AM';
  h = h % 12 == 0 ? 12 : h % 12;
  return '$h:$mm $suffix';
}

/// جهت قبله از شمال جغرافیایی (درجه)
double qiblaBearing(double lat, double lon) {
  final p1 = lat * rad, p2 = kaabaLat * rad, dl = (kaabaLon - lon) * rad;
  final y = math.sin(dl);
  final x = math.cos(p1) * math.tan(p2) - math.sin(p1) * math.cos(dl);
  return (math.atan2(y, x) * deg + 360) % 360;
}

/// وقت بعدی نسبت به دقیقه فعلی روز (nowMin)
class NextPrayer {
  final String key;
  final String at;
  final int? inMin;
  final bool tomorrow;
  const NextPrayer(this.key, this.at, this.inMin, this.tomorrow);
}

NextPrayer nextPrayer(DayPrayers p, int nowMin, {DayPrayers? tomorrow}) {
  const order = ['fajr', 'sunrise', 'dhuhr', 'asr', 'maghrib', 'isha'];
  for (final k in order) {
    final m = p.minuteOf(k);
    if (m != null && m > nowMin) return NextPrayer(k, p.text(k), m - nowMin, false);
  }
  final t = tomorrow ?? p;
  final f = t.minuteOf('fajr');
  return NextPrayer('fajr', t.text('fajr'), f != null ? 1440 - nowMin + f : null, true);
}
