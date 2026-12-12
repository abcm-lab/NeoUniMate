// ماه: فاز و درصد روشنایی، «قمر در عقرب» (طول دایرةالبروجی حاره‌ای ۲۱۰ تا ۲۴۰ درجه،
// روش تقویم‌های رسمی ایران)، و موقعیت خورشید نسبت به قبله — برگردان taqvim.js.

import 'dart:math' as math;

import 'astro.dart';

const double scorpioFrom = 210;
const double scorpioTo = 240;

double _moonLonAt(double jd) => moonPosition(jd).lon;

// پیدا کردن دقیق لحظه عبور طول ماه از target با دونیم‌سازی
double _refineMoonCrossing(double a, double b, double target) {
  var fa = norm180(_moonLonAt(a) - target);
  for (var i = 0; i < 40 && b - a > 1e-6; i++) {
    final mid = (a + b) / 2;
    final fm = norm180(_moonLonAt(mid) - target);
    if (fa < 0 && fm >= 0) {
      b = mid;
    } else {
      a = mid;
      fa = fm;
    }
  }
  return (a + b) / 2;
}

// اولین عبور رو به بالا در بازه (گام ۶ ساعته + دونیم‌سازی)
double? _findUpwardMoonCrossing(double jFrom, double jTo, double target) {
  var prev = _moonLonAt(jFrom);
  for (var j = jFrom + 0.25; j <= jTo + 1e-9; j += 0.25) {
    final cur = _moonLonAt(j);
    if (norm180(prev - target) < 0 && norm180(cur - target) >= 0) {
      return _refineMoonCrossing(j - 0.25, j, target);
    }
    prev = cur;
  }
  return null;
}

List<double>? _scorpioWindowAt(double jd) {
  final lon = _moonLonAt(jd);
  if (lon < scorpioFrom || lon > scorpioTo) return null;
  final entry = _findUpwardMoonCrossing(jd - 3, jd, scorpioFrom);
  final exit = _findUpwardMoonCrossing(jd, jd + 3, scorpioTo);
  return entry != null && exit != null ? [entry, exit] : null;
}

List<double>? _nextScorpioWindow(double jd) {
  final entry = _findUpwardMoonCrossing(jd, jd + 40, scorpioFrom);
  if (entry == null) return null;
  final exit = _findUpwardMoonCrossing(entry, entry + 4, scorpioTo);
  return exit != null ? [entry, exit] : null;
}

/// وضعیت قمر در عقرب برای یک روز محلی
class ScorpioInfo {
  final bool active; // پنجره با این روز هم‌پوشانی دارد
  final bool enteredToday; // ورود ماه به عقرب امروز است
  final double? entryJd, exitJd;
  const ScorpioInfo(this.active, this.enteredToday, this.entryJd, this.exitJd);

  DateTime? get entry => entryJd == null
      ? null
      : DateTime.fromMillisecondsSinceEpoch(msFromJd(entryJd!).round(), isUtc: true);
  DateTime? get exit => exitJd == null
      ? null
      : DateTime.fromMillisecondsSinceEpoch(msFromJd(exitJd!).round(), isUtc: true);
}

/// قمر در عقرب برای روز dn با اختلاف ساعت utcOffset (پیش‌فرض تهران)
ScorpioInfo scorpioForDay(int dn, [double utcOffset = 3.5]) {
  final jdA = 2440587.5 + dn - utcOffset / 24;
  final jdMid = jdA + 0.5;
  var win = _scorpioWindowAt(jdMid);
  if (win == null) {
    final nxt = _nextScorpioWindow(jdA - 0.02);
    if (nxt != null && nxt[0] < jdA + 1) win = nxt;
  }
  if (win == null) return const ScorpioInfo(false, false, null, null);
  final enteredToday = win[0] >= jdA - 1e-9 && win[0] < jdA + 1;
  final active = win[1] > jdA && win[0] < jdA + 1;
  return ScorpioInfo(active, enteredToday, win[0], win[1]);
}

/// پنجره‌های قمر در عقرب پیش‌رو (حداکثر count پنجره در days روز آینده)
List<ScorpioInfo> upcomingScorpio(int fromDn, {int count = 3, int days = 60, double utcOffset = 3.5}) {
  final out = <ScorpioInfo>[];
  var jd = 2440587.5 + fromDn - utcOffset / 24;
  final end = jd + days;
  while (out.length < count && jd < end) {
    final w = _nextScorpioWindow(jd);
    if (w == null || w[0] > end) break;
    out.add(ScorpioInfo(true, false, w[0], w[1]));
    jd = w[1] + 0.1;
  }
  return out;
}

/// فاز ماه: کشیدگی (درجه)، روشنایی ۰..۱، شماره فاز ۰..۷ (۰ ماه نو، ۴ بدر)
class MoonPhase {
  final double elong, illum;
  final int phase;
  const MoonPhase(this.elong, this.illum, this.phase);

  /// آیا ماه رو به افزایش است (هلال اول تا بدر)
  bool get waxing => elong < 180;

  static const names = [
    'ماه نو',
    'هلال افزاینده',
    'تربیع اول',
    'کوژ افزاینده',
    'بدر کامل',
    'کوژ کاهنده',
    'تربیع دوم',
    'هلال کاهنده',
  ];
  String get nameFa => names[phase];
}

MoonPhase moonPhaseAtJd(double jd) {
  final elong = norm360(moonPosition(jd).lon - sunPosition(jd).lon);
  final illum = (1 - math.cos(elong * rad)) / 2;
  final phase = jsRound(elong / 45) % 8;
  return MoonPhase(elong, illum, phase);
}

/// فاز ماه برای ظهر روز dn به وقت محلی
MoonPhase moonPhaseForDay(int dn, [double utcOffset = 3.5]) =>
    moonPhaseAtJd(2440587.5 + dn + 0.5 - utcOffset / 24);

/// فاز ماه برای یک لحظه
MoonPhase moonPhaseAt(DateTime t) =>
    moonPhaseAtJd(t.millisecondsSinceEpoch / dayMs + 2440587.5);

/// ارتفاع و سمت خورشید (سمت از شمال، ساعتگرد)
({double alt, double az}) sunAltAz(double jd, double lat, double lonE) {
  final p = sunPosition(jd);
  final h = norm180(gmst(jd) + lonE - p.ra) * rad;
  final phi = lat * rad, dec = p.dec * rad;
  final alt = math.asin(math.sin(phi) * math.sin(dec) + math.cos(phi) * math.cos(dec) * math.cos(h)) * deg;
  final az = norm360(math.atan2(math.sin(h), math.cos(h) * math.sin(phi) - math.tan(dec) * math.cos(phi)) * deg + 180);
  return (alt: alt, az: az);
}

/// خورشید نسبت به قبله در ساعت‌های ۹، ۱۲ و ۱۵ — delta منفی یعنی خورشید سمت چپ قبله
List<({int hour, double alt, double az, double delta})> sunQiblaReport(
    int dn, double lat, double lonE, double utcOffset, double qiblaDeg) {
  final jdNoon = 2440587.5 + dn + 0.5 - utcOffset / 24;
  return [
    for (final h in [-3, 0, 3])
      () {
        final s = sunAltAz(jdNoon + h / 24, lat, lonE);
        return (hour: (12 + h + 24) % 24, alt: s.alt, az: s.az, delta: norm180(s.az - qiblaDeg));
      }()
  ];
}
