// گاه‌شماری‌ها: شمسی (نجومی و حسابی ۳۳ساله)، هجری قمری (رسمی ایران، Odeh،
// ام‌القری، جدولی) و میلادی — برگردان taqvim.js.
// «dn» شماره روز از ۱۹۷۰/۰۱/۰۱ است و همه تبدیل‌ها از راه آن انجام می‌شود.

import 'astro.dart';

const double tehranOffsetH = 3.5;
const _leapResidues = [1, 5, 9, 13, 17, 22, 26, 30];
const _anchorYear = 1403;
final int _anchorDN = gregToDN(2024, 3, 20);

int _leapCount33(int n) {
  final r = imod(n, 33);
  return 8 * fdiv(n, 33) + _leapResidues.where((x) => x <= r).length;
}

int _daysBefore33(int jy) => 365 * (jy - 1) + _leapCount33(jy - 1);
final int _arithEpoch = _anchorDN - _daysBefore33(_anchorYear);

/// تقویم هجری شمسی. method: 'astronomical' (لحظه اعتدال به وقت تهران) یا 'arithmetic'
class JalaliCal {
  final String method;
  final Map<int, int> _cache = {};
  JalaliCal([this.method = 'astronomical']);

  /// روز آغاز نوروز: اگر تحویل سال پیش از ظهر تهران باشد همان روز، وگرنه فردا
  int _nowruzStart(int jy) {
    final ms = msFromJd(seasonJD(jy + 621, 0));
    final local = ms + tehranOffsetH * 36e5;
    final dn = (local / dayMs).floor();
    final hours = (local - dn * dayMs) / 36e5;
    return hours < 12 ? dn : dn + 1;
  }

  /// لحظه تحویل سال (UTC) برای سال jy
  DateTime equinoxUtc(int jy) => DateTime.fromMillisecondsSinceEpoch(
      msFromJd(seasonJD(jy + 621, 0)).round(),
      isUtc: true);

  int yearStart(int jy) {
    if (method == 'arithmetic') return _arithEpoch + _daysBefore33(jy);
    return _cache.putIfAbsent(jy, () => _nowruzStart(jy));
  }

  int yearLength(int jy) => yearStart(jy + 1) - yearStart(jy);
  bool isLeap(int jy) => yearLength(jy) == 366;
  int monthLength(int jy, int jm) {
    if (jm <= 6) return 31;
    if (jm <= 11) return 30;
    return isLeap(jy) ? 30 : 29;
  }

  int toDN(int jy, int jm, int jd) {
    final before = jm <= 7 ? (jm - 1) * 31 : 186 + (jm - 7) * 30;
    return yearStart(jy) + before + jd - 1;
  }

  DateParts fromDN(int dn) {
    var jy = ((dn - gregToDN(622, 3, 21)) / 365.2425).floor() + 1;
    while (dn < yearStart(jy)) {
      jy--;
    }
    while (dn >= yearStart(jy + 1)) {
      jy++;
    }
    final doy = dn - yearStart(jy);
    final jm = doy < 186 ? doy ~/ 31 + 1 : (doy - 186) ~/ 30 + 7;
    final jd = doy - (jm <= 7 ? (jm - 1) * 31 : 186 + (jm - 7) * 30) + 1;
    return DateParts(jy, jm, jd);
  }
}

// آغاز ماه‌های قمری اعلام‌شده رسمی در ایران (لنگرها)
const Map<String, String> officialIran = {
  '1447-09': '2026-02-19',
  '1447-10': '2026-03-21',
  '1447-11': '2026-04-19',
  '1447-12': '2026-05-18',
  '1448-01': '2026-06-16',
  '1448-02': '2026-07-16',
  '1448-03': '2026-08-14',
  '1448-04': '2026-09-13',
  '1448-05': '2026-10-12',
  '1448-06': '2026-11-11',
  '1448-07': '2026-12-11',
  '1448-08': '2027-01-10',
  '1448-09': '2027-02-08',
  '1448-10': '2027-03-10',
};

// داده فشرده ام‌القری (هر بیت = ماه ۳۰ روزه) از ۱۳۰۰ تا ۱۶۰۰
const int _uqFirstYear = 1300;
const int _uqLastYear = 1600;
const int _uqStartDN = -31826;
const String _uqHex =
    'aaad54ec96d46ea36caad5556a9792ba95d4ada55cd2d69574ab54b6a5ad4aea4f51768b6a5ad52d695b49da4dd26d955ac9b62baa5b52ba956caae92f49762b6956acaba4bd25d92dc96d54daa5b52ba55b49b655729754b6a3752b6556aaab52bc95d4ada55caad69574ab94baa5b52b6a5752768b745b5555a95b49da4dd26e936aaad54db25d52da95b4aba55b49b64b715b4ab5a55d25e92ec96d4ae996b4aba93d49da4db2ab94baa5b52ba95b2ab5555c4bd23d91da95b4ab5a56d2b693b49b6556a9754b6a56caad555b29b92ba95d4ada55aaab595749764baa5b52b6a56e4db25b52b6a5ad2ae92f49764b6a56acad655d49da4dd16d955aa5b52da95b4ad5956ca6e4aea4f52b6956aaab54bd25d92ea96d4ada95b4aba55b29b54d6a97547693749b5556aa6b52ba8bd46da35caad64db26b94baa5b52b695751768b725b52b5655b49da4ed16d8b6aa6d52da95d4ada95b4ab653729762ba95b2ab5555b25d92ec96d2ae956b4aba55d29d54daa9b54baa3b49ba4daaaad52da95d45ea2ec9ad556b26b94baa5d52da95b52ba8bb45b92da95ab4ada4ed16e8b6a56d535695d4ada8dd46da55b29d62bb15b4ab955aaaae92ec8f5276956aaad655d29d';
const int _uqMonths = 3612;

// زنجیره ازپیش‌محاسبه‌شده روش «ایران» (بدون جابه‌جایی و اصلاح دستی) برای سرعت روی گوشی:
// همان خروجی _buildChain افزونه؛ با تغییر لنگرهای رسمی باید دوباره تولید شود (taqvim_gen).
const int _iranStartDN = -31825;
const String _iranHex =
    '52b68b7497a4baa5b52b6a56d2ada4dd25d92ec96d4ada95b2aba95b49764b725752ba95acab5555ca5d52ea95e4aea56d2ad655aaab54baa5752ba95b29b5556aab5535a95d4aea4ed26e92ea9ad54daa5d52da95b49ba4baa5b52d6a96d4aea56d26e92ec96d4b6a56d2ada95b49ba4bb25b92ba95acab6556d26e92f29754aea5752b5955aaad54db25d52ba95d4ada55aaab5536a96d4aea5751b695729754d5aa5b52da95d46da4dd26d54d6a6754b6a57527693749b64b6a5ad2ada95d4ada4dd25d8ada95d4ada9574a768b745794baa5b52b6556aaad54db15d8aea96d4ada55b2ab5556a9762b715752ba9572ab5556aa6d52da95d2aea36d26d555aa6b52baa5b51ba4bb29b54d6a5b54b5a56d4ada2dd15e4aea96d4ada95d4aba8db45ba2ba95b52b6556b2ad956ca6d8aec5752b6a56d2ad955b29b52bb15b8aba55b2ab5556a9ad4aea96d26e94f4975536aaad52da95b52ba55d25d94daa6b54b6a56d2aea2ed16e4af29754b5a56d4ada55d45da2dc95d4ad695b4ab5956c9764b6c5752b6956d2ad955d26d92dc95d4ada55d2ad5556a9b54b725752769374ab653aaaad52da95d4aea55d2ad92eaa6b5556a5b52b695749764b725754b6a56d4ad';

final int _epochCivilDN = gregToDN(622, 7, 19);
const int _idx1447 = 1446 * 12;
final int _k1447 = nearestNewMoonIndex(jdFromDN(gregToDN(2025, 6, 25)) + 0.44);
const int _rangeFirst = (_uqFirstYear - 1) * 12;
const int _rangeLast = _uqLastYear * 12 - 1;
const hijriCriteria = ['odeh', 'yallop', 'conjunction', 'iran'];
const hijriMethods = ['iran', 'umalqura', 'tabular', 'tabular-thu', 'astro'];
const double _iranElongMin = 7.7;

final Map<int, int> _officialIdx = {
  for (final e in officialIran.entries)
    (int.parse(e.key.split('-')[0]) - 1) * 12 + int.parse(e.key.split('-')[1]) - 1:
        gregToDN(int.parse(e.value.split('-')[0]), int.parse(e.value.split('-')[1]),
            int.parse(e.value.split('-')[2])),
};

int _tabularStart(int idx, int epoch) {
  final y = fdiv(idx, 12) + 1;
  final m = imod(idx, 12) + 1;
  return epoch + (y - 1) * 354 + fdiv(3 + 11 * y, 30) + (29.5 * (m - 1)).ceil();
}

List<int>? _uqStartsCache;
List<int> _uqStarts() {
  if (_uqStartsCache != null) return _uqStartsCache!;
  final s = List<int>.filled(_uqMonths + 1, 0);
  s[0] = _uqStartDN;
  for (var i = 0; i < _uqMonths; i++) {
    final bit = (int.parse(_uqHex[i >> 2], radix: 16) >> (3 - (i & 3))) & 1;
    s[i + 1] = s[i] + 29 + bit;
  }
  return _uqStartsCache = s;
}

/// تقویم هجری قمری.
/// method: 'iran' (رسمی ایران + محاسبه رؤیت از تهران)، 'astro' (رؤیت با criterion)،
/// 'umalqura'، 'tabular'، 'tabular-thu'. offset: جابه‌جایی روز.
/// overrides: {'1447-09': '2026-02-19'} برای اصلاح دستی آغاز ماه.
class HijriCal {
  final String method;
  final int offset;
  late final String criterion;
  late final double lat, lon, tz;
  List<int>? _chain;
  final Map<int, int> _anchors;
  final Map<int, int> _userAnchors = {};
  final Map<int, int> overrides = {};
  final List<String> rejected = [];
  HijriCal? _calc;

  HijriCal({
    this.method = 'iran',
    this.offset = 0,
    String? criterion,
    double? lat,
    double? lon,
    double? tz,
    Map<String, String> overrides = const {},
  }) : _anchors = method == 'iran' ? Map.of(_officialIdx) : {} {
    this.criterion = method == 'iran'
        ? 'iran'
        : (hijriCriteria.contains(criterion) ? criterion! : 'odeh');
    if (method == 'iran') {
      this.lat = 35.6892;
      this.lon = 51.389;
      this.tz = 3.5;
    } else {
      this.lat = lat ?? 35.6892;
      this.lon = lon ?? 51.389;
      this.tz = tz ?? 3.5;
    }
    _applyOverrides(overrides);
  }

  bool usesChain() => method == 'iran' || method == 'astro';
  bool isEstimate() => usesChain();

  bool _visible(double ss) {
    if (criterion == 'conjunction') return true;
    final c = crescentAt(ss, lat, lon, 0);
    if (criterion == 'iran') return c.moonAlt > -0.83 && c.elong >= _iranElongMin;
    return criterion == 'yallop' ? c.yallopQ >= -0.014 : c.odehV >= 5.65;
  }

  int _kFor(int idx) => _k1447 + (idx - _idx1447);

  int _independentStart(int idx) {
    final conj = newMoonJD(_kFor(idx));
    final d0 = localDN(msFromJd(conj), tz);
    for (var j = 0; j < 4; j++) {
      final ss = sunEvent(d0 + j, lat, lon, tz, 'set');
      if (ss != null && conj < ss && _visible(ss)) return d0 + j + 1;
    }
    return d0 + 4;
  }

  int? _anchor(int idx) => _userAnchors[idx] ?? _anchors[idx];

  // زنجیره آغاز ماه‌ها: هر ماه از روز ۲۹ ماه قبل بررسی رؤیت (یا لنگر رسمی)
  void _buildChain([int from = 0]) {
    const n = _rangeLast - _rangeFirst + 2;
    // میان‌بُر: روش ایران بدون اصلاح دستی ← جدول آماده
    if (_chain == null && method == 'iran' && _userAnchors.isEmpty) {
      final s = List<int>.filled(n, 0);
      s[0] = _iranStartDN;
      for (var i = 0; i < n - 1; i++) {
        final bit = (int.parse(_iranHex[i >> 2], radix: 16) >> (3 - (i & 3))) & 1;
        s[i + 1] = s[i] + 29 + bit;
      }
      _chain = s;
      return;
    }
    if (_chain == null) {
      _chain = List<int>.filled(n, 0);
      from = 0;
    }
    final starts = _chain!;
    for (var i = from; i < n; i++) {
      final a = _anchor(_rangeFirst + i);
      if (a != null) {
        starts[i] = a;
        continue;
      }
      if (i == 0) {
        starts[0] = _independentStart(_rangeFirst);
        continue;
      }
      final prev = starts[i - 1];
      final conj = newMoonJD(_kFor(_rangeFirst + i));
      final ss = sunEvent(prev + 28, lat, lon, tz, 'set');
      final seen = ss != null && conj < ss && _visible(ss);
      starts[i] = prev + (seen ? 29 : 30);
    }
  }

  /// منبع آغاز ماه: 'user' | 'official' | 'computed'
  String sourceOf(int y, int m) {
    final idx = (y - 1) * 12 + (m - 1);
    if (overrides.containsKey(idx)) return 'user';
    if (method == 'iran' && _anchors.containsKey(idx)) return 'official';
    return 'computed';
  }

  int calculatedStart(int y, int m) {
    final idx = (y - 1) * 12 + (m - 1);
    if (_userAnchors.isEmpty) return _startNoOverride(idx);
    _calc ??= HijriCal(method: method, offset: offset, criterion: criterion, lat: lat, lon: lon, tz: tz);
    return _calc!._startNoOverride(idx);
  }

  int _baseStart(int idx) {
    if (method == 'tabular-thu') return _tabularStart(idx, _epochCivilDN - 1);
    if (idx >= _rangeFirst && idx <= _rangeLast + 1) {
      if (method == 'umalqura') return _uqStarts()[idx - _rangeFirst];
      if (usesChain()) {
        if (_chain == null) _buildChain();
        return _chain![idx - _rangeFirst];
      }
    }
    return _tabularStart(idx, _epochCivilDN);
  }

  int _startNoOverride(int idx) => _baseStart(idx) + offset;
  int monthStartIdx(int idx) => overrides[idx] ?? _startNoOverride(idx);

  void _applyOverrides(Map<String, String> obj) {
    final entries = <List<Object>>[];
    final mkRe = RegExp(r'^(\d{1,4})-(\d{1,2})$');
    final mvRe = RegExp(r'^(\d{4})-(\d{1,2})-(\d{1,2})$');
    obj.forEach((k, v) {
      final mk = mkRe.firstMatch(k.trim());
      final mv = mvRe.firstMatch(v.trim());
      if (mk == null || mv == null) {
        rejected.add('$k:format');
        return;
      }
      final km = int.parse(mk[2]!), vm = int.parse(mv[2]!), vd = int.parse(mv[3]!);
      if (km < 1 || km > 12 || vm < 1 || vm > 12 || vd < 1 || vd > 31) {
        rejected.add('$k:format');
        return;
      }
      entries.add([(int.parse(mk[1]!) - 1) * 12 + km - 1, gregToDN(int.parse(mv[1]!), vm, vd), k]);
    });
    entries.sort((a, b) => (a[0] as int).compareTo(b[0] as int));
    for (final e in entries) {
      final idx = e[0] as int, dn = e[1] as int, key = e[2] as String;
      final prev = monthStartIdx(idx - 1);
      final l1 = dn - prev;
      if (usesChain() && idx >= _rangeFirst && idx <= _rangeLast) {
        if (l1 != 29 && l1 != 30) {
          rejected.add('$key:length');
          continue;
        }
        _userAnchors[idx] = dn - offset;
        overrides[idx] = dn;
        if (_chain == null) {
          _buildChain();
        } else {
          _buildChain(idx - _rangeFirst);
        }
      } else {
        final l2 = monthStartIdx(idx + 1) - dn;
        if ((l1 == 29 || l1 == 30) && (l2 == 29 || l2 == 30)) {
          overrides[idx] = dn;
        } else {
          rejected.add('$key:length');
        }
      }
    }
  }

  bool isOverridden(int y, int m) => overrides.containsKey((y - 1) * 12 + (m - 1));
  int monthStart(int y, int m) => monthStartIdx((y - 1) * 12 + (m - 1));
  int monthLength(int y, int m) =>
      monthStartIdx((y - 1) * 12 + m) - monthStartIdx((y - 1) * 12 + (m - 1));
  int yearLength(int y) => monthStart(y + 1, 1) - monthStart(y, 1);
  int toDN(int y, int m, int d) => monthStart(y, m) + d - 1;

  DateParts fromDN(int dn) {
    var idx = ((dn - _epochCivilDN) / 29.530589).floor();
    while (monthStartIdx(idx + 1) <= dn) {
      idx++;
    }
    while (monthStartIdx(idx) > dn) {
      idx--;
    }
    return DateParts(fdiv(idx, 12) + 1, imod(idx, 12) + 1, dn - monthStartIdx(idx) + 1);
  }
}

/// نوع گاه‌شماری
enum Cal { jalali, hijri, gregorian }

/// یک فصل (اعتدال/انقلاب) که روی یک روز می‌افتد
class SeasonEvent {
  final int kind; // ۰ بهار، ۱ تابستان، ۲ پاییز، ۳ زمستان
  final double ms; // لحظه UTC به میلی‌ثانیه
  final int dn;
  const SeasonEvent(this.kind, this.ms, this.dn);
}

/// موتور اصلی: هر سه گاه‌شماری روی یک شماره روز مشترک
class TaqvimEngine {
  final JalaliCal jalali;
  final HijriCal hijri;
  final double utcOffset;
  final double seasonOffset;
  final Map<int, List<SeasonEvent>> _seasons = {};

  TaqvimEngine({
    String jalaliMethod = 'astronomical',
    String hijriMethod = 'iran',
    int hijriOffset = 0,
    String? hijriCriterion,
    Map<String, String> hijriOverrides = const {},
    double? lat,
    double? lon,
    this.utcOffset = 3.5,
    this.seasonOffset = 3.5,
  })  : jalali = JalaliCal(jalaliMethod),
        hijri = HijriCal(
            method: hijriMethod,
            offset: hijriOffset,
            criterion: hijriCriterion,
            overrides: hijriOverrides,
            lat: lat,
            lon: lon,
            tz: utcOffset);

  DateParts toParts(Cal cal, int dn) => switch (cal) {
        Cal.gregorian => dnToGreg(dn),
        Cal.jalali => jalali.fromDN(dn),
        Cal.hijri => hijri.fromDN(dn),
      };

  int toDN(Cal cal, int y, int m, int d) => switch (cal) {
        Cal.gregorian => gregToDN(y, m, d),
        Cal.jalali => jalali.toDN(y, m, d),
        Cal.hijri => hijri.toDN(y, m, d),
      };

  int monthLength(Cal cal, int y, int m) => switch (cal) {
        Cal.gregorian => gregMonthLength(y, m),
        Cal.jalali => jalali.monthLength(y, m),
        Cal.hijri => hijri.monthLength(y, m),
      };

  bool isValid(Cal cal, int y, int m, int d) {
    if (m < 1 || m > 12 || d < 1) return false;
    if (cal == Cal.hijri && y < 1) return false;
    return d <= monthLength(cal, y, m);
  }

  int weekday(int dn) => weekdayOf(dn);

  /// اعتدال‌ها و انقلاب‌هایی که روی روز dn (به وقت ایران) می‌افتند
  List<SeasonEvent> seasonsOn(int dn) {
    final gy = dnToGreg(dn).y;
    final list = _seasons.putIfAbsent(gy, () {
      return [
        for (var k = 0; k < 4; k++)
          () {
            final ms = msFromJd(seasonJD(gy, k));
            return SeasonEvent(k, ms, localDN(ms, seasonOffset));
          }()
      ];
    });
    return list.where((s) => s.dn == dn).toList();
  }
}
