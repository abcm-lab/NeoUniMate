// موتور نجومی تقویم (برگردان دقیق taqvim.js از افزونه Taqvim به Dart خالص).
// شامل: شماره روز (dn = روز از ۱۹۷۰/۰۱/۰۱)، موقعیت خورشید و ماه (Meeus)،
// ماه نو، اعتدال‌ها و انقلاب‌ها، طلوع/غروب، و رؤیت هلال (Odeh/Yallop).
// همه محاسبات آفلاین است و هیچ بسته اضافه‌ای لازم ندارد.

import 'dart:math' as math;

const double dayMs = 864e5;
const double rad = math.pi / 180;
const double deg = 180 / math.pi;

/// باقیمانده همیشه مثبت (مثل mod در JS افزونه)
double fmod(double a, double b) => (a % b + b) % b;
int imod(int a, int b) => (a % b + b) % b;
double norm360(double x) => fmod(x, 360);
double norm180(double x) => fmod(x + 180, 360) - 180;
double sind(double x) => math.sin(x * rad);
double cosd(double x) => math.cos(x * rad);
double tand(double x) => math.tan(x * rad);

/// تقسیم صحیح رو به پایین (Math.floor(a/b) در JS)
int fdiv(int a, int b) => (a / b).floor();

/// گرد کردن مثل Math.round در JS (نیمه همیشه رو به بالا)
int jsRound(double x) => (x + 0.5).floor();

/// تاریخ میلادی ← شماره روز
int gregToDN(int y, int m, int d) {
  y -= m <= 2 ? 1 : 0;
  final era = fdiv(y, 400);
  final yoe = y - era * 400;
  final doy = fdiv(153 * (m + (m > 2 ? -3 : 9)) + 2, 5) + d - 1;
  final doe = yoe * 365 + fdiv(yoe, 4) - fdiv(yoe, 100) + doy;
  return era * 146097 + doe - 719468;
}

/// یک تاریخ ساده (سال، ماه، روز) در هر گاه‌شماری
class DateParts {
  final int y, m, d;
  const DateParts(this.y, this.m, this.d);
  @override
  String toString() => '$y-$m-$d';
  @override
  bool operator ==(Object other) =>
      other is DateParts && other.y == y && other.m == m && other.d == d;
  @override
  int get hashCode => Object.hash(y, m, d);
}

/// شماره روز ← تاریخ میلادی
DateParts dnToGreg(int dn) {
  final z = dn + 719468;
  final era = fdiv(z, 146097);
  final doe = z - era * 146097;
  final yoe = fdiv(doe - fdiv(doe, 1460) + fdiv(doe, 36524) - fdiv(doe, 146096), 365);
  final doy = doe - (365 * yoe + fdiv(yoe, 4) - fdiv(yoe, 100));
  final mp = fdiv(5 * doy + 2, 153);
  final d = doy - fdiv(153 * mp + 2, 5) + 1;
  final m = mp < 10 ? mp + 3 : mp - 9;
  return DateParts(yoe + era * 400 + (m <= 2 ? 1 : 0), m, d);
}

/// روز هفته: ۰ = یکشنبه ... ۶ = شنبه (هماهنگ با افزونه)
int weekdayOf(int dn) => imod(dn + 4, 7);
bool isGregLeap(int y) => y % 4 == 0 && y % 100 != 0 || y % 400 == 0;
int gregMonthLength(int y, int m) =>
    [31, isGregLeap(y) ? 29 : 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31][m - 1];
double msFromJd(double jd) => (jd - 2440587.5) * dayMs;
double jdFromDN(int dn) => dn + 2440587.5;
int localDN(double ms, double utcOffsetHours) =>
    ((ms + utcOffsetHours * 36e5) / dayMs).floor();

/// شماره روز از DateTime (فقط تاریخ تقویمی آن)
int dnOfDate(DateTime d) => gregToDN(d.year, d.month, d.day);
DateTime dateOfDn(int dn) {
  final g = dnToGreg(dn);
  return DateTime(g.y, g.m, g.d);
}

// ───────────── نجوم ─────────────
const double j2000 = 2451545;
double decimalYear(double jd) => 2e3 + (jd - j2000) / 365.25;

num _p(num x, int n) => math.pow(x, n);

/// اختلاف زمان دینامیکی و جهانی (ΔT) به ثانیه
double deltaT(double y) {
  double t;
  if (y < 1800) {
    t = (y - 1820) / 100;
    return -20 + 32 * t * t;
  }
  if (y < 1860) {
    t = y - 1800;
    return (13.72 - 0.332447 * t + 68612e-7 * _p(t, 2) + 41116e-7 * _p(t, 3) -
            37436e-8 * _p(t, 4) + 121272e-10 * _p(t, 5) - 1699e-10 * _p(t, 6) +
            875e-12 * _p(t, 7))
        .toDouble();
  }
  if (y < 1900) {
    t = y - 1860;
    return (7.62 + 0.5737 * t - 0.251754 * _p(t, 2) + 0.01680668 * _p(t, 3) -
            4473624e-10 * _p(t, 4) + _p(t, 5) / 233174)
        .toDouble();
  }
  if (y < 1920) {
    t = y - 1900;
    return (-2.79 + 1.494119 * t - 0.0598939 * _p(t, 2) + 61966e-7 * _p(t, 3) -
            197e-6 * _p(t, 4))
        .toDouble();
  }
  if (y < 1941) {
    t = y - 1920;
    return (21.2 + 0.84493 * t - 0.0761 * _p(t, 2) + 20936e-7 * _p(t, 3))
        .toDouble();
  }
  if (y < 1961) {
    t = y - 1950;
    return (29.07 + 0.407 * t - _p(t, 2) / 233 + _p(t, 3) / 2547).toDouble();
  }
  if (y < 1986) {
    t = y - 1975;
    return (45.45 + 1.067 * t - _p(t, 2) / 260 - _p(t, 3) / 718).toDouble();
  }
  if (y < 2005) {
    t = y - 2e3;
    return (63.86 + 0.3345 * t - 0.060374 * _p(t, 2) + 17275e-7 * _p(t, 3) +
            651814e-9 * _p(t, 4) + 2373599e-11 * _p(t, 5))
        .toDouble();
  }
  if (y < 2050) {
    t = y - 2e3;
    return 62.92 + 0.32217 * t + 5589e-6 * t * t;
  }
  if (y < 2150) {
    return (-20 + 32 * _p((y - 1820) / 100, 2) - 0.5628 * (2150 - y)).toDouble();
  }
  t = (y - 1820) / 100;
  return -20 + 32 * t * t;
}

double jdToJde(double jd) => jd + deltaT(decimalYear(jd)) / 86400;
double jdeToJd(double jde) => jde - deltaT(decimalYear(jde)) / 86400;

double gmst(double jd) {
  final t = (jd - j2000) / 36525;
  return norm360(280.46061837 +
      360.98564736629 * (jd - j2000) +
      387933e-9 * t * t -
      t * t * t / 3871e4);
}

double meanObliquity(double t) =>
    23 +
    26 / 60 +
    21.448 / 3600 -
    (46.815 * t + 59e-5 * t * t - 1813e-6 * t * t * t) / 3600;

class SunPos {
  final double lon, ra, dec, r, eps;
  const SunPos(this.lon, this.ra, this.dec, this.r, this.eps);
}

/// موقعیت ظاهری خورشید
SunPos sunPosition(double jd) {
  final t = (jdToJde(jd) - j2000) / 36525;
  final l0 = norm360(280.46646 + 36000.76983 * t + 3032e-7 * t * t);
  final m = norm360(357.52911 + 35999.05029 * t - 1537e-7 * t * t);
  final e = 0.016708634 - 42037e-9 * t - 1267e-10 * t * t;
  final c = (1.914602 - 4817e-6 * t - 14e-6 * t * t) * sind(m) +
      (0.019993 - 101e-6 * t) * sind(2 * m) +
      289e-6 * sind(3 * m);
  final trueLon = l0 + c;
  final v = m + c;
  final r = 1.000001018 * (1 - e * e) / (1 + e * cosd(v));
  final om = 125.04 - 1934.136 * t;
  final lon = norm360(trueLon - 569e-5 - 478e-5 * sind(om));
  final eps = meanObliquity(t) + 256e-5 * cosd(om);
  final ra = norm360(math.atan2(cosd(eps) * sind(lon), cosd(lon)) * deg);
  final dec = math.asin(sind(eps) * sind(lon)) * deg;
  return SunPos(lon, ra, dec, r, eps);
}

// جمله‌های تناوبی طول و فاصله ماه (Meeus جدول ۴۷.A)
const List<List<int>> _moonLR = [
  [0, 0, 1, 0, 6288774, -20905355], [2, 0, -1, 0, 1274027, -3699111],
  [2, 0, 0, 0, 658314, -2955968], [0, 0, 2, 0, 213618, -569925],
  [0, 1, 0, 0, -185116, 48888], [0, 0, 0, 2, -114332, -3149],
  [2, 0, -2, 0, 58793, 246158], [2, -1, -1, 0, 57066, -152138],
  [2, 0, 1, 0, 53322, -170733], [2, -1, 0, 0, 45758, -204586],
  [0, 1, -1, 0, -40923, -129620], [1, 0, 0, 0, -34720, 108743],
  [0, 1, 1, 0, -30383, 104755], [2, 0, 0, -2, 15327, 10321],
  [0, 0, 1, 2, -12528, 0], [0, 0, 1, -2, 10980, 79661],
  [4, 0, -1, 0, 10675, -34782], [0, 0, 3, 0, 10034, -23210],
  [4, 0, -2, 0, 8548, -21636], [2, 1, -1, 0, -7888, 24208],
  [2, 1, 0, 0, -6766, 30824], [1, 0, -1, 0, -5163, -8379],
  [1, 1, 0, 0, 4987, -16675], [2, -1, 1, 0, 4036, -12831],
  [2, 0, 2, 0, 3994, -10445], [4, 0, 0, 0, 3861, -11650],
  [2, 0, -3, 0, 3665, 14403], [0, 1, -2, 0, -2689, -7003],
  [2, 0, -1, 2, -2602, 0], [2, -1, -2, 0, 2390, 10056],
  [1, 0, 1, 0, -2348, 6322], [2, -2, 0, 0, 2236, -9884],
  [0, 1, 2, 0, -2120, 5751], [0, 2, 0, 0, -2069, 0],
  [2, -2, -1, 0, 2048, -4950], [2, 0, 1, -2, -1773, 4130],
  [2, 0, 0, 2, -1595, 0], [4, -1, -1, 0, 1215, -3958],
  [0, 0, 2, 2, -1110, 0], [3, 0, -1, 0, -892, 3258],
  [2, 1, 1, 0, -810, 2616], [4, -1, -2, 0, 759, -1897],
  [0, 2, -1, 0, -713, -2117], [2, 2, -1, 0, -700, 2354],
  [2, 1, -2, 0, 691, 0], [2, -1, 0, -2, 596, 0],
  [4, 0, 1, 0, 549, -1423], [0, 0, 4, 0, 537, -1117],
  [4, -1, 0, 0, 520, -1571], [1, 0, -2, 0, -487, -1739],
  [2, 1, 0, -2, -399, 0], [0, 0, 2, -2, -381, -4421],
  [1, 1, 1, 0, 351, 0], [3, 0, -2, 0, -340, 0],
  [4, 0, -3, 0, 330, 0], [2, -1, 2, 0, 327, 0],
  [0, 2, 1, 0, -323, 1165], [1, 1, -1, 0, 299, 0],
  [2, 0, 3, 0, 294, 0], [2, 0, -1, -2, 0, 8752],
];
// جمله‌های عرض ماه (Meeus جدول ۴۷.B)
const List<List<int>> _moonB = [
  [0, 0, 0, 1, 5128122], [0, 0, 1, 1, 280602], [0, 0, 1, -1, 277693],
  [2, 0, 0, -1, 173237], [2, 0, -1, 1, 55413], [2, 0, -1, -1, 46271],
  [2, 0, 0, 1, 32573], [0, 0, 2, 1, 17198], [2, 0, 1, -1, 9266],
  [0, 0, 2, -1, 8822], [2, -1, 0, -1, 8216], [2, 0, -2, -1, 4324],
  [2, 0, 1, 1, 4200], [2, 1, 0, -1, -3359], [2, -1, -1, 1, 2463],
  [2, -1, 0, 1, 2211], [2, -1, -1, -1, 2065], [0, 1, -1, -1, -1870],
  [4, 0, -1, -1, 1828], [0, 1, 0, 1, -1794], [0, 0, 0, 3, -1749],
  [0, 1, -1, 1, -1565], [1, 0, 0, 1, -1491], [0, 1, 1, 1, -1475],
  [0, 1, 1, -1, -1410], [0, 1, 0, -1, -1344], [1, 0, 0, -1, -1335],
  [0, 0, 3, 1, 1107], [4, 0, 0, -1, 1021], [4, 0, -1, 1, 833],
  [0, 0, 1, -3, 777], [4, 0, -2, 1, 671], [2, 0, 0, -3, 607],
  [2, 0, 2, -1, 596], [2, -1, 1, -1, 491], [2, 0, -2, 1, -451],
  [0, 0, 3, -1, 439], [2, 0, 2, 1, 422], [2, 0, -3, -1, 421],
  [2, 1, -1, 1, -366], [2, 1, 0, 1, -351], [4, 0, 0, 1, 331],
  [2, -1, 1, 1, 315], [2, -2, 0, -1, 302], [0, 0, 1, 3, -283],
  [2, 1, 1, -1, -229], [1, 1, 0, -1, 223], [1, 1, 0, 1, 223],
  [0, 1, -2, -1, -220], [2, 1, -1, -1, -220], [1, 0, 1, 1, -185],
  [2, -1, -2, -1, 181], [0, 1, 2, 1, -177], [4, 0, -2, -1, 176],
  [4, -1, -1, -1, 166], [1, 0, 1, -1, -164], [4, 0, 1, -1, 132],
  [1, 0, -1, -1, -119], [4, -1, 0, -1, 115], [2, -2, 0, 1, 107],
];

class MoonPos {
  final double lon, lat, dist, eps, dpsi;
  const MoonPos(this.lon, this.lat, this.dist, this.eps, this.dpsi);
}

/// موقعیت ظاهری ماه
MoonPos moonPosition(double jd) {
  final t = (jdToJde(jd) - j2000) / 36525;
  final t2 = t * t, t3 = t2 * t, t4 = t3 * t;
  final lp = norm360(218.3164477 + 481267.88123421 * t - 15786e-7 * t2 + t3 / 538841 - t4 / 65194e3);
  final dd = norm360(297.8501921 + 445267.1114034 * t - 18819e-7 * t2 + t3 / 545868 - t4 / 113065e3);
  final mm = norm360(357.5291092 + 35999.0502909 * t - 1536e-7 * t2 + t3 / 2449e4);
  final mp = norm360(134.9633964 + 477198.8675055 * t + 87414e-7 * t2 + t3 / 69699 - t4 / 14712e3);
  final f = norm360(93.272095 + 483202.0175233 * t - 36539e-7 * t2 - t3 / 3526e3 + t4 / 86331e4);
  final a1 = norm360(119.75 + 131.849 * t);
  final a2 = norm360(53.09 + 479264.29 * t);
  final a3 = norm360(313.45 + 481266.484 * t);
  final e2 = 1 - 2516e-6 * t - 74e-7 * t2;
  double sl = 0, sr = 0, sb = 0;
  for (final r in _moonLR) {
    final arg = r[0] * dd + r[1] * mm + r[2] * mp + r[3] * f;
    final am = r[1].abs();
    final ef = am == 1 ? e2 : am == 2 ? e2 * e2 : 1.0;
    sl += r[4] * ef * sind(arg);
    sr += r[5] * ef * cosd(arg);
  }
  for (final r in _moonB) {
    final arg = r[0] * dd + r[1] * mm + r[2] * mp + r[3] * f;
    final am = r[1].abs();
    final ef = am == 1 ? e2 : am == 2 ? e2 * e2 : 1.0;
    sb += r[4] * ef * sind(arg);
  }
  sl += 3958 * sind(a1) + 1962 * sind(lp - f) + 318 * sind(a2);
  sb += -2235 * sind(lp) + 382 * sind(a3) + 175 * sind(a1 - f) + 175 * sind(a1 + f) + 127 * sind(lp - mp) - 115 * sind(lp + mp);
  final om = 125.04452 - 1934.136261 * t;
  final ls = 280.4665 + 36000.7698 * t;
  final dpsi = (-17.2 * sind(om) - 1.32 * sind(2 * ls) - 0.23 * sind(2 * lp) + 0.21 * sind(2 * om)) / 3600;
  final deps = (9.2 * cosd(om) + 0.57 * cosd(2 * ls) + 0.1 * cosd(2 * lp) - 0.09 * cosd(2 * om)) / 3600;
  return MoonPos(norm360(lp + sl / 1e6 + dpsi), sb / 1e6, 385000.56 + sr / 1e3,
      meanObliquity(t) + deps, dpsi);
}

const double synodicMonth = 29.530588861;

/// لحظه ماه نو شماره k (JDE)
double newMoonJDE(int k) {
  final t = k / 1236.85, t2 = t * t, t3 = t2 * t, t4 = t3 * t;
  final jde = 2451550.09766 + synodicMonth * k + 15437e-8 * t2 - 15e-8 * t3 + 73e-11 * t4;
  final e2 = 1 - 2516e-6 * t - 74e-7 * t2;
  final m = norm360(2.5534 + 29.1053567 * k - 14e-7 * t2 - 11e-8 * t3);
  final mp = norm360(201.5643 + 385.81693528 * k + 0.0107582 * t2 + 1238e-8 * t3 - 58e-9 * t4);
  final f = norm360(160.7108 + 390.67050284 * k - 16118e-7 * t2 - 227e-8 * t3 + 11e-9 * t4);
  final omg = norm360(124.7746 - 1.56375588 * k + 20672e-7 * t2 + 215e-8 * t3);
  var c = -0.4072 * sind(mp) + 0.17241 * e2 * sind(m) + 0.01608 * sind(2 * mp) + 0.01039 * sind(2 * f) +
      739e-5 * e2 * sind(mp - m) - 514e-5 * e2 * sind(mp + m) + 208e-5 * e2 * e2 * sind(2 * m) -
      111e-5 * sind(mp - 2 * f) - 57e-5 * sind(mp + 2 * f) + 56e-5 * e2 * sind(2 * mp + m) -
      42e-5 * sind(3 * mp) + 42e-5 * e2 * sind(m + 2 * f) + 38e-5 * e2 * sind(m - 2 * f) -
      24e-5 * e2 * sind(2 * mp - m) - 17e-5 * sind(omg) - 7e-5 * sind(mp + 2 * m) +
      4e-5 * sind(2 * mp - 2 * f) + 4e-5 * sind(3 * m) + 3e-5 * sind(mp + m - 2 * f) +
      3e-5 * sind(2 * mp + 2 * f) - 3e-5 * sind(mp + m + 2 * f) + 3e-5 * sind(mp - m + 2 * f) -
      2e-5 * sind(mp - m - 2 * f) - 2e-5 * sind(3 * mp + m) + 2e-5 * sind(4 * mp);
  final a = <List<double>>[
    [299.77 + 0.107408 * k - 9173e-6 * t2, 325e-6],
    [251.88 + 0.016321 * k, 165e-6],
    [251.83 + 26.651886 * k, 164e-6],
    [349.42 + 36.412478 * k, 126e-6],
    [84.66 + 18.206239 * k, 11e-5],
    [141.74 + 53.303771 * k, 62e-6],
    [207.14 + 2.453732 * k, 6e-5],
    [154.84 + 7.30686 * k, 56e-6],
    [34.52 + 27.261239 * k, 47e-6],
    [207.19 + 0.121824 * k, 42e-6],
    [291.34 + 1.844379 * k, 4e-5],
    [161.72 + 24.198154 * k, 37e-6],
    [239.56 + 25.513099 * k, 35e-6],
    [331.55 + 3.592518 * k, 23e-6],
  ];
  for (final x in a) {
    c += x[1] * sind(x[0]);
  }
  return jde + c;
}

double newMoonJD(int k) => jdeToJd(newMoonJDE(k));
int nearestNewMoonIndex(double jd) =>
    jsRound((jd - 2451550.09766) / synodicMonth);

const List<List<double>> _seasonTerms = [
  [485, 324.96, 1934.136], [203, 337.23, 32964.467], [199, 342.08, 20.186],
  [182, 27.85, 445267.112], [156, 73.14, 45036.886], [136, 171.52, 22518.443],
  [77, 222.54, 65928.934], [74, 296.72, 3034.906], [70, 243.58, 9037.513],
  [58, 119.81, 33718.147], [52, 297.17, 150.678], [50, 21.02, 2281.226],
  [45, 247.54, 29929.562], [44, 325.15, 31555.956], [29, 60.93, 4443.417],
  [18, 155.12, 67555.328], [17, 288.79, 4562.452], [16, 198.04, 62894.029],
  [14, 199.76, 31436.921], [12, 95.39, 14577.848], [12, 287.11, 31931.756],
  [12, 320.81, 34777.259], [9, 227.73, 1222.114], [8, 15.45, 16859.074],
];
const List<List<double>> _seasonMean = [
  [2451623.80984, 365242.37404, 0.05169, -411e-5, -57e-5], // اعتدال بهاری
  [2451716.56767, 365241.62603, 325e-5, 888e-5, -3e-4], // انقلاب تابستانی
  [2451810.21715, 365242.01767, -0.11575, 337e-5, 78e-5], // اعتدال پاییزی
  [2451900.05952, 365242.74049, -0.06223, -823e-5, 32e-5], // انقلاب زمستانی
];

/// لحظه اعتدال/انقلاب سال میلادی (kind: ۰ بهار، ۱ تابستان، ۲ پاییز، ۳ زمستان) به JD
double seasonJD(int year, int kind) {
  final y = (year - 2e3) / 1e3;
  final s = _seasonMean[kind];
  final jde0 = s[0] + s[1] * y + s[2] * y * y + s[3] * y * y * y + s[4] * y * y * y * y;
  final t = (jde0 - j2000) / 36525;
  final w = 35999.373 * t - 2.47;
  final dl = 1 + 0.0334 * cosd(w) + 7e-4 * cosd(2 * w);
  double s2 = 0;
  for (final x in _seasonTerms) {
    s2 += x[0] * cosd(x[1] + x[2] * t);
  }
  return jdeToJd(jde0 + 1e-5 * s2 / dl);
}

/// طلوع ('rise')، غروب ('set') یا ظهر ('noon') خورشید برای روز dn — خروجی JD یا null
double? sunEvent(int dn, double lat, double lonE, double tz, String kind,
    [double alt = -0.833]) {
  final noonLocal = 2440587.5 + dn + 0.5 - tz / 24;
  var jd = noonLocal + (kind == 'set' ? 0.25 : kind == 'rise' ? -0.25 : 0);
  for (var i = 0; i < 6; i++) {
    final p = sunPosition(jd);
    final h = norm180(gmst(jd) + lonE - p.ra);
    double target = 0;
    if (kind != 'noon') {
      final cosH0 = (sind(alt) - sind(lat) * sind(p.dec)) / (cosd(lat) * cosd(p.dec));
      if (cosH0 > 1 || cosH0 < -1) return null;
      target = (kind == 'set' ? 1 : -1) * math.acos(cosH0) * deg;
    }
    jd += norm180(target - h) / 360.985647;
  }
  return jd;
}

class Crescent {
  final double moonAlt, sunAlt, arcv, elong, w, odehV, yallopQ, moonLon, moonDist;
  const Crescent(this.moonAlt, this.sunAlt, this.arcv, this.elong, this.w,
      this.odehV, this.yallopQ, this.moonLon, this.moonDist);
}

/// وضعیت هلال در لحظه jd برای یک مکان (برای معیار رؤیت)
Crescent crescentAt(double jd, double lat, double lonE, [double height = 0]) {
  final mp = moonPosition(jd);
  final sp = sunPosition(jd);
  final lam = mp.lon, bet = mp.lat, eps = mp.eps;
  final ra = norm360(math.atan2(sind(lam) * cosd(eps) - tand(bet) * sind(eps), cosd(lam)) * deg);
  final dec = math.asin(sind(bet) * cosd(eps) + cosd(bet) * sind(eps) * sind(lam)) * deg;
  final theta = gmst(jd) + mp.dpsi * cosd(eps) + lonE;
  final h = theta - ra;
  final sinPi = 6378.14 / mp.dist;
  final u = math.atan(0.99664719 * tand(lat));
  final rhoSin = 0.99664719 * math.sin(u) + height / 6378140 * sind(lat);
  final rhoCos = math.cos(u) + height / 6378140 * cosd(lat);
  final dAlpha = math.atan2(-rhoCos * sinPi * sind(h), cosd(dec) - rhoCos * sinPi * cosd(h));
  final decT = math.atan2((sind(dec) - rhoSin * sinPi) * math.cos(dAlpha),
          cosd(dec) - rhoCos * sinPi * cosd(h)) * deg;
  final raT = ra + dAlpha * deg;
  final hT = h - dAlpha * deg;
  final moonAlt = math.asin(sind(lat) * sind(decT) + cosd(lat) * cosd(decT) * cosd(hT)) * deg;
  final hs = theta - sp.ra;
  final sunAlt = math.asin(sind(lat) * sind(sp.dec) + cosd(lat) * cosd(sp.dec) * cosd(hs)) * deg;
  final cosElong = sind(decT) * sind(sp.dec) + cosd(decT) * cosd(sp.dec) * cosd(raT - sp.ra);
  final elong = math.acos(math.max(-1.0, math.min(1.0, cosElong))) * deg;
  final sdGeo = math.asin(1737.4 / mp.dist) * deg * 60;
  final sd = sdGeo * (1 + sind(moonAlt) * sinPi);
  final w = sd * (1 - cosElong);
  final arcv = moonAlt - sunAlt;
  final poly = -0.1018 * w * w * w + 0.7319 * w * w - 6.3226 * w;
  final odehV = arcv - (7.1651 + poly);
  final yallopQ = (arcv - (11.8371 + poly)) / 10;
  return Crescent(moonAlt, sunAlt, arcv, elong, w, odehV, yallopQ, mp.lon, mp.dist);
}
