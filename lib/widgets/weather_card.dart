// کارت آب‌وهوای صفحه خانه (مطابق تصویر مرجع weather-reference.jpg):
// شهر + انتخاب شهر، تاریخ شمسی، ساعت بزرگ زنده با AM/PM، وضعیت هوا (و ماه در شب)
// و ردیف سه‌شاخص شیشه‌ای: دما، سرعت باد، رطوبت.
// داده از Open-Meteo (رایگان، بدون کلید) با dart:io؛ آخرین نتیجه در تنظیم 'weather.cache'
// ذخیره می‌شود تا بدون اینترنت هم با زمان به‌روزرسانی‌اش نمایش داده شود.
// پس‌زمینه فقط گرادیان و نقاشی سبک است (بدون عکس شبکه‌ای) تا روی A02s سبک بماند.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../db/app_db.dart';
import '../taqvim/astro.dart' show dayMs;
import '../taqvim/taqvim.dart';
import '../utils/fa.dart';

/// شهری که برای آب‌وهوا (یا اوقات شرعی) انتخاب شده
class PickedCity {
  final String name;
  final double lat, lon;
  final String? taqvimId; // اگر از فهرست شهرهای تقویم باشد
  const PickedCity(this.name, this.lat, this.lon, [this.taqvimId]);

  Map<String, Object?> toJson() =>
      {'name': name, 'lat': lat, 'lon': lon, 'id': taqvimId};
  static PickedCity? fromJson(Object? j) {
    if (j is! Map) return null;
    final lat = (j['lat'] as num?)?.toDouble(), lon = (j['lon'] as num?)?.toDouble();
    if (lat == null || lon == null) return null;
    return PickedCity('${j['name'] ?? ''}', lat, lon, j['id'] as String?);
  }

  static const tehran = PickedCity('تهران', 35.6892, 51.389, 'tehran');
}

/// آخرین وضعیت هوا
class WeatherNow {
  final double temp, wind, humidity;
  final int code; // کد WMO
  final DateTime at; // زمان دریافت
  const WeatherNow(this.temp, this.wind, this.humidity, this.code, this.at);

  Map<String, Object?> toJson() => {
        't': temp,
        'w': wind,
        'h': humidity,
        'c': code,
        'at': at.millisecondsSinceEpoch,
      };
  static WeatherNow? fromJson(Object? j) {
    if (j is! Map) return null;
    try {
      return WeatherNow(
          (j['t'] as num).toDouble(),
          (j['w'] as num).toDouble(),
          (j['h'] as num).toDouble(),
          (j['c'] as num).toInt(),
          DateTime.fromMillisecondsSinceEpoch((j['at'] as num).toInt()));
    } catch (_) {
      return null;
    }
  }
}

/// دسته وضعیت برای انتخاب پس‌زمینه
enum Sky { clear, partly, cloudy, fog, rain, snow, storm }

Sky skyOf(int code) {
  if (code <= 1) return Sky.clear;
  if (code == 2) return Sky.partly;
  if (code == 3) return Sky.cloudy;
  if (code == 45 || code == 48) return Sky.fog;
  if (code >= 71 && code <= 77 || code == 85 || code == 86) return Sky.snow;
  if (code >= 95) return Sky.storm;
  return Sky.rain; // ۵۱ تا ۶۷ و ۸۰ تا ۸۲
}

/// متن فارسی کد WMO
String weatherText(int code, bool day) {
  switch (code) {
    case 0:
      return day ? 'آفتابی' : 'صاف';
    case 1:
      return 'عمدتاً صاف';
    case 2:
      return 'نیمه‌ابری';
    case 3:
      return 'ابری';
    case 45:
    case 48:
      return 'مه';
    case 51:
    case 53:
    case 55:
    case 56:
    case 57:
      return 'نم‌نم باران';
    case 61:
    case 63:
    case 66:
      return 'باران';
    case 65:
    case 67:
      return 'باران شدید';
    case 71:
    case 73:
    case 75:
    case 77:
      return 'برف';
    case 80:
    case 81:
    case 82:
      return 'رگبار';
    case 85:
    case 86:
      return 'بارش برف';
    case 95:
    case 96:
    case 99:
      return 'رعدوبرق';
  }
  return '—';
}

// ───────────── شبکه (Open-Meteo) ─────────────
Future<Object?> _getJson(String url) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
  try {
    final req = await client.getUrl(Uri.parse(url));
    final res = await req.close().timeout(const Duration(seconds: 12));
    if (res.statusCode != 200) return null;
    final body = await res.transform(utf8.decoder).join();
    return jsonDecode(body);
  } catch (_) {
    return null;
  } finally {
    client.close(force: true);
  }
}

Future<WeatherNow?> fetchWeather(PickedCity c) async {
  final j = await _getJson('https://api.open-meteo.com/v1/forecast'
      '?latitude=${c.lat}&longitude=${c.lon}'
      '&current=temperature_2m,relative_humidity_2m,wind_speed_10m,weather_code,is_day');
  if (j is! Map || j['current'] is! Map) return null;
  final cur = j['current'] as Map;
  try {
    return WeatherNow(
        (cur['temperature_2m'] as num).toDouble(),
        (cur['wind_speed_10m'] as num).toDouble(),
        (cur['relative_humidity_2m'] as num).toDouble(),
        (cur['weather_code'] as num).toInt(),
        DateTime.now());
  } catch (_) {
    return null;
  }
}

/// جستجوی شهر با سرویس geocoding (نام فارسی)
Future<List<PickedCity>> searchCities(String q) async {
  final j = await _getJson('https://geocoding-api.open-meteo.com/v1/search'
      '?name=${Uri.encodeQueryComponent(q)}&count=10&language=fa');
  if (j is! Map || j['results'] is! List) return [];
  return [
    for (final r in j['results'] as List)
      if (r is Map && r['latitude'] is num && r['longitude'] is num)
        PickedCity(
            [r['name'], r['admin1'], r['country']]
                .whereType<String>()
                .where((s) => s.isNotEmpty)
                .toSet()
                .join('، '),
            (r['latitude'] as num).toDouble(),
            (r['longitude'] as num).toDouble()),
  ];
}

/// برگه انتخاب شهر: فهرست ۱۴۶ شهر تقویم (اول ایران) + جستجوی آنلاین (اختیاری)
Future<PickedCity?> showCityPicker(BuildContext context,
    {bool online = true, String? title}) {
  return showModalBottomSheet<PickedCity>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _CityPicker(online: online, title: title),
  );
}

class _CityPicker extends StatefulWidget {
  final bool online;
  final String? title;
  const _CityPicker({required this.online, this.title});
  @override
  State<_CityPicker> createState() => _CityPickerState();
}

class _CityPickerState extends State<_CityPicker> {
  final q = TextEditingController();
  List<PickedCity> remote = [];
  bool searching = false;
  Timer? _debounce;

  // شهرهای ایران اول، بقیه بعد
  late final List<TvCity> base = [
    ...tvCities.where((c) => c.cc == 'IR'),
    ...tvCities.where((c) => c.cc != 'IR'),
  ];

  @override
  void dispose() {
    _debounce?.cancel();
    q.dispose();
    super.dispose();
  }

  void _onChanged(String v) {
    setState(() {});
    if (!widget.online) return;
    _debounce?.cancel();
    if (v.trim().length < 2) {
      setState(() => remote = []);
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 600), () async {
      setState(() => searching = true);
      final r = await searchCities(v.trim());
      if (mounted) {
        setState(() {
          remote = r;
          searching = false;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final s = q.text.trim().toLowerCase();
    final local = s.isEmpty
        ? base
        : base
            .where((c) => c.fa.contains(s) || c.en.toLowerCase().contains(s))
            .toList();
    return SizedBox(
      height: MediaQuery.of(context).size.height * .75,
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Text(widget.title ?? 'انتخاب شهر',
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: TextField(
            controller: q,
            onChanged: _onChanged,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: widget.online ? 'نام شهر (فهرست یا جستجوی آنلاین)' : 'نام شهر',
              suffixIcon: searching
                  ? const Padding(
                      padding: EdgeInsets.all(12),
                      child: SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2)))
                  : null,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          // فهرست تنبل برای سبکی روی گوشی
          child: ListView.builder(
            itemCount: remote.length + local.length,
            itemBuilder: (_, i) {
              if (i < remote.length) {
                final r = remote[i];
                return ListTile(
                  leading: Icon(Icons.travel_explore, color: cs.primary),
                  title: Text(r.name),
                  subtitle: Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(
                        '${r.lat.toStringAsFixed(2)}, ${r.lon.toStringAsFixed(2)}',
                        textAlign: TextAlign.end,
                        style: const TextStyle(fontSize: 11)),
                  ),
                  onTap: () => Navigator.pop(context, r),
                );
              }
              final c = local[i - remote.length];
              return ListTile(
                dense: true,
                leading: const Icon(Icons.location_city_outlined),
                title: Text(c.fa),
                trailing: Text(c.en,
                    style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
                onTap: () =>
                    Navigator.pop(context, PickedCity(c.fa, c.lat, c.lon, c.id)),
              );
            },
          ),
        ),
      ]),
    );
  }
}

// ───────────── کارت ─────────────
class WeatherCard extends StatefulWidget {
  const WeatherCard({super.key});
  @override
  State<WeatherCard> createState() => _WeatherCardState();
}

class _WeatherCardState extends State<WeatherCard> {
  PickedCity city = PickedCity.tehran;
  WeatherNow? data;
  bool loading = false;
  bool failed = false;
  DateTime now = DateTime.now();
  Timer? _clock, _refresh;

  @override
  void initState() {
    super.initState();
    _init();
    _scheduleClock();
    // هر ۳۰ دقیقه یک بار هوا تازه می‌شود
    _refresh = Timer.periodic(const Duration(minutes: 30), (_) => _fetch());
  }

  // ساعت دقیقاً سر هر دقیقه به‌روز می‌شود (نه هر ثانیه، برای مصرف کمتر)
  void _scheduleClock() {
    final n = DateTime.now();
    final wait = Duration(seconds: 60 - n.second, milliseconds: -n.millisecond);
    _clock = Timer(wait, () {
      if (!mounted) return;
      setState(() => now = DateTime.now());
      _scheduleClock();
    });
  }

  @override
  void dispose() {
    _clock?.cancel();
    _refresh?.cancel();
    super.dispose();
  }

  Future<void> _init() async {
    final db = AppDb.instance;
    try {
      final c = PickedCity.fromJson(jsonDecode(await db.getSetting('weather.city') ?? 'null'));
      if (c != null) city = c;
      final cache = jsonDecode(await db.getSetting('weather.cache') ?? 'null');
      if (cache is Map && cache['lat'] == city.lat && cache['lon'] == city.lon) {
        data = WeatherNow.fromJson(cache);
      }
    } catch (_) {}
    if (mounted) setState(() {});
    // اگر کش قدیمی‌تر از ۲۰ دقیقه است، تازه کن
    if (data == null || DateTime.now().difference(data!.at).inMinutes > 20) {
      _fetch();
    }
  }

  Future<void> _fetch() async {
    if (loading) return;
    setState(() {
      loading = true;
      failed = false;
    });
    final c = city;
    final w = await fetchWeather(c);
    if (!mounted) return;
    if (w != null && c == city) {
      data = w;
      await AppDb.instance.setSetting(
          'weather.cache', jsonEncode({...w.toJson(), 'lat': c.lat, 'lon': c.lon}));
    }
    if (!mounted) return;
    setState(() {
      loading = false;
      failed = w == null;
    });
  }

  Future<void> _pickCity() async {
    final c = await showCityPicker(context, title: 'شهر آب‌وهوا');
    if (c == null || !mounted) return;
    setState(() {
      city = c;
      data = null;
    });
    await AppDb.instance.setSetting('weather.city', jsonEncode(c.toJson()));
    _fetch();
  }

  /// روز یا شب از ارتفاع واقعی خورشید در شهر (بدون اینترنت)
  bool get _isDay {
    final jd = now.toUtc().millisecondsSinceEpoch / dayMs + 2440587.5;
    return sunAltAz(jd, city.lat, city.lon).alt > -0.833;
  }

  @override
  Widget build(BuildContext context) {
    final day = _isDay;
    final w = data;
    final sky = w == null ? Sky.clear : skyOf(w.code);
    final t = Taqvim.I;
    final dn = t.todayDN(now);
    final j = t.jalali(dn);
    final moon = moonPhaseAt(now);
    final hh = now.hour.toString().padLeft(2, '0');
    final mm = now.minute.toString().padLeft(2, '0');
    const white = Colors.white;
    const soft = Color(0xFFD7E3FF);

    String cond;
    if (w == null) {
      cond = loading ? 'در حال دریافت…' : (failed ? 'بدون اتصال' : '—');
    } else {
      cond = weatherText(w.code, day);
    }
    final stale = w != null && DateTime.now().difference(w.at).inMinutes > 60;

    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: Container(
        decoration: BoxDecoration(
          gradient: _skyGradient(sky, day),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: const Color(0x55AAC3FF)),
        ),
        child: Stack(children: [
          // صحنه نقاشی‌شده: هاله خورشید/ماه، ستاره، ابر، باران یا برف
          Positioned.fill(
            child: RepaintBoundary(
              child: CustomPaint(painter: _ScenePainter(sky, day, moon.illum)),
            ),
          ),
          Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: _fetch,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                child: Column(children: [
                  // ردیف بالا: تاریخ (راست) و شهر (چپ)
                  Row(children: [
                    const Icon(Icons.calendar_month_rounded, color: Color(0xFFC4B5FD), size: 20),
                    const SizedBox(width: 6),
                    Text('${t.weekdayName(dn)} ${faNum(j.d)} ${jalaliMonthsFa[j.m - 1]}',
                        style: const TextStyle(color: white, fontSize: 13, fontWeight: FontWeight.w600)),
                    const Spacer(),
                    InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: _pickCity,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          const Icon(Icons.keyboard_arrow_down_rounded, color: soft, size: 20),
                          const SizedBox(width: 2),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 120),
                            child: Text(city.name.split('،').first,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    color: white, fontSize: 16, fontWeight: FontWeight.w700)),
                          ),
                          const SizedBox(width: 6),
                          const Icon(Icons.location_on_rounded, color: white, size: 20),
                        ]),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 6),
                  // ساعت بزرگ (راست) و وضعیت هوا (چپ)
                  Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Text('$hh:$mm',
                                style: const TextStyle(
                                    color: white,
                                    fontSize: 54,
                                    height: 1.05,
                                    fontWeight: FontWeight.w300,
                                    letterSpacing: 1,
                                    shadows: [Shadow(color: Color(0x55000000), blurRadius: 12)])),
                            const SizedBox(width: 6),
                            Text(now.hour >= 12 ? 'PM' : 'AM',
                                style: const TextStyle(
                                    color: white, fontSize: 15, fontWeight: FontWeight.w700)),
                          ]),
                    ),
                    const Spacer(),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                        Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(_condIcon(sky, day), color: white, size: 20),
                          const SizedBox(width: 6),
                          Text(cond,
                              style: const TextStyle(
                                  color: white, fontSize: 14, fontWeight: FontWeight.w600)),
                        ]),
                        if (!day)
                          Text('${moon.nameFa} • ${faNum((moon.illum * 100).round())}٪',
                              style: const TextStyle(color: soft, fontSize: 10)),
                      ]),
                    ),
                  ]),
                  // خط نازک زیر ساعت
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: FractionallySizedBox(
                      widthFactor: .52,
                      child: Container(
                          height: 1.2,
                          margin: const EdgeInsets.only(top: 4, bottom: 14),
                          color: const Color(0x66C8D6FF)),
                    ),
                  ),
                  // سه‌شاخص شیشه‌ای
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
                    decoration: BoxDecoration(
                      color: const Color(0x26FFFFFF),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: const Color(0x40C8D6FF)),
                    ),
                    child: IntrinsicHeight(
                      child: Row(children: [
                        _metric(Icons.water_drop_rounded, const Color(0xFF60A5FA),
                            w == null ? '—' : '${w.humidity.round()}%', 'رطوبت'),
                        _sep(),
                        _metric(Icons.air_rounded, const Color(0xFF93C5FD),
                            w == null ? '—' : '${w.wind.round()} km/h', 'سرعت باد'),
                        _sep(),
                        _metric(Icons.thermostat_rounded, const Color(0xFFC4B5FD),
                            w == null ? '—' : '${w.temp.round()}°C', 'دمای هوا'),
                      ]),
                    ),
                  ),
                  if (w != null && (stale || failed))
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                          'آخرین به‌روزرسانی: ${_agoText(w.at)}${failed ? ' • بدون اتصال' : ''}',
                          style: const TextStyle(color: soft, fontSize: 10)),
                    ),
                ]),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  String _agoText(DateTime at) {
    final d = DateTime.now().difference(at);
    final hm = minutesToText(at.hour * 60 + at.minute);
    if (d.inDays >= 1) return '${jalaliShort(at)} $hm';
    return 'ساعت $hm';
  }

  Widget _sep() => const VerticalDivider(width: 10, thickness: 1, color: Color(0x40AAC3FF));

  Widget _metric(IconData icon, Color c, String value, String label) => Expanded(
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Flexible(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Directionality(
                textDirection: TextDirection.ltr,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(value,
                      style: const TextStyle(
                          color: Colors.white, fontSize: 17, fontWeight: FontWeight.w600)),
                ),
              ),
              const SizedBox(height: 2),
              Text(label,
                  maxLines: 1,
                  style: const TextStyle(color: Color(0xFFC9D6F5), fontSize: 11)),
            ]),
          ),
          const SizedBox(width: 6),
          Icon(icon, color: c, size: 24),
        ]),
      );

  IconData _condIcon(Sky s, bool day) {
    switch (s) {
      case Sky.clear:
        return day ? Icons.wb_sunny_rounded : Icons.nightlight_round;
      case Sky.partly:
        return day ? Icons.wb_cloudy_outlined : Icons.nights_stay_outlined;
      case Sky.cloudy:
        return Icons.cloud_rounded;
      case Sky.fog:
        return Icons.foggy;
      case Sky.rain:
        return Icons.grain_rounded;
      case Sky.snow:
        return Icons.ac_unit_rounded;
      case Sky.storm:
        return Icons.thunderstorm_rounded;
    }
  }
}

/// گرادیان پس‌زمینه بر اساس وضعیت هوا و روز/شب (رنگ‌های ماکاپ weather8)
LinearGradient _skyGradient(Sky s, bool day) {
  List<Color> c;
  if (!day) {
    c = switch (s) {
      Sky.clear || Sky.partly => const [Color(0xFF131A3C), Color(0xFF2A3470), Color(0xFF0E142E)],
      Sky.cloudy || Sky.fog => const [Color(0xFF1E2338), Color(0xFF353C58), Color(0xFF171B2C)],
      Sky.rain || Sky.storm => const [Color(0xFF10172E), Color(0xFF223052), Color(0xFF0B1124)],
      Sky.snow => const [Color(0xFF26304F), Color(0xFF46557E), Color(0xFF1C2440)],
    };
  } else {
    c = switch (s) {
      Sky.clear => const [Color(0xFF2E5FB0), Color(0xFF4E86D8), Color(0xFF2A5AA6)],
      Sky.partly => const [Color(0xFF3567AE), Color(0xFF6A93CF), Color(0xFF3A5E98)],
      Sky.cloudy => const [Color(0xFF3A4468), Color(0xFF4A5878), Color(0xFF2C3552)],
      Sky.fog => const [Color(0xFF59647E), Color(0xFF7C879E), Color(0xFF4C566E)],
      Sky.rain => const [Color(0xFF1C2748), Color(0xFF2A3860), Color(0xFF141D3A)],
      Sky.storm => const [Color(0xFF1A1E36), Color(0xFF2E2F52), Color(0xFF111327)],
      Sky.snow => const [Color(0xFF5B7BB0), Color(0xFF8FA9D4), Color(0xFF5170A3)],
    };
  }
  return LinearGradient(
      begin: Alignment.topLeft, end: Alignment.bottomRight, colors: c, stops: const [0, .5, 1]);
}

/// نقاشی سبک صحنه: فقط وقتی وضعیت عوض شود دوباره کشیده می‌شود
class _ScenePainter extends CustomPainter {
  final Sky sky;
  final bool day;
  final double moonIllum;
  _ScenePainter(this.sky, this.day, this.moonIllum);

  @override
  void paint(Canvas canvas, Size size) {
    final rnd = math.Random(7); // ثابت تا ستاره‌ها هر بار همان‌جا باشند
    final glowC = Offset(size.width * .42, size.height * .22);
    final clearish = sky == Sky.clear || sky == Sky.partly;
    // هاله خورشید یا ماه
    final glow = Paint()
      ..shader = RadialGradient(colors: [
        (day ? const Color(0xFFFFD678) : const Color(0xFFD7E1FF))
            .withOpacity(clearish ? (day ? .55 : .35) : .18),
        Colors.transparent,
      ]).createShader(Rect.fromCircle(center: glowC, radius: size.width * .32));
    canvas.drawCircle(glowC, size.width * .32, glow);
    if (!day && clearish) {
      // قرص ماه با سایه فاز (تقریبی)
      final r = size.width * .045;
      canvas.drawCircle(glowC, r, Paint()..color = const Color(0xCCE8EEFF));
      final shade = (1 - moonIllum) * 2 * r;
      canvas.drawCircle(glowC.translate(-shade, 0), r,
          Paint()..color = const Color(0xFF1F2A5C).withOpacity(.85));
      // ستاره‌ها
      final star = Paint()..color = Colors.white.withOpacity(.7);
      for (var i = 0; i < 26; i++) {
        canvas.drawCircle(
            Offset(rnd.nextDouble() * size.width, rnd.nextDouble() * size.height * .6),
            rnd.nextDouble() * 1.1 + .3,
            star);
      }
    }
    if (day && sky == Sky.clear) {
      canvas.drawCircle(glowC, size.width * .05, Paint()..color = const Color(0xDDFFE7A3));
    }
    // ابرها: بیضی‌های نیمه‌شفاف بدون blur
    if (sky != Sky.clear) {
      final cloud = Paint()
        ..color = Colors.white.withOpacity(sky == Sky.partly ? .10 : .08);
      for (var i = 0; i < 5; i++) {
        final cx = size.width * (.15 + .18 * i);
        final cy = size.height * (.18 + .08 * (i % 2));
        canvas.drawOval(
            Rect.fromCenter(center: Offset(cx, cy), width: size.width * .38, height: size.height * .16),
            cloud);
      }
    }
    // باران یا برف
    if (sky == Sky.rain || sky == Sky.storm) {
      final p = Paint()
        ..color = const Color(0x55BFD5FF)
        ..strokeWidth = 1.2;
      for (var i = 0; i < 40; i++) {
        final x = rnd.nextDouble() * size.width, y = rnd.nextDouble() * size.height;
        canvas.drawLine(Offset(x, y), Offset(x - 4, y + 10), p);
      }
    } else if (sky == Sky.snow) {
      final p = Paint()..color = Colors.white.withOpacity(.6);
      for (var i = 0; i < 40; i++) {
        canvas.drawCircle(Offset(rnd.nextDouble() * size.width, rnd.nextDouble() * size.height),
            rnd.nextDouble() * 1.6 + .6, p);
      }
    }
    // افق کوه‌مانند پایین کارت برای عمق
    final hill = Path()..moveTo(0, size.height);
    for (var x = 0.0; x <= size.width; x += size.width / 12) {
      hill.lineTo(x, size.height * (.72 + .05 * math.sin(x / size.width * math.pi * 3)));
    }
    hill
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(hill, Paint()..color = Colors.black.withOpacity(.14));
  }

  @override
  bool shouldRepaint(_ScenePainter o) =>
      o.sky != sky || o.day != day || (o.moonIllum - moonIllum).abs() > .02;
}
