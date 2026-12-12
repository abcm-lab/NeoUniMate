import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../db/app_db.dart';
import '../models/models.dart';
import '../utils/fa.dart';
import '../widgets/anim.dart';
import '../widgets/glass.dart';
import '../widgets/jalali_picker.dart';

/// دقیقه → «۱ ساعت و ۲۰ دقیقه»
String _dur(int m) {
  if (m < 60) return '${faNum(m)} دقیقه';
  final h = m ~/ 60, r = m % 60;
  return r == 0 ? '${faNum(h)} ساعت' : '${faNum(h)} ساعت و ${faNum(r)} دقیقه';
}

/// آمار مطالعه (از جلسه‌های پومودورو یا ثبت دستی)
class StudyStatsScreen extends StatefulWidget {
  const StudyStatsScreen({super.key});

  @override
  State<StudyStatsScreen> createState() => _StudyStatsScreenState();
}

class _StudyStatsScreenState extends State<StudyStatsScreen> {
  int range = 7; // ۷، ۳۰ یا ۰ = ترم جاری
  int days = 7; // تعداد روزهای بازه
  List<int> perDay = []; // دقیقه هر روز در بازه
  List<int> year = []; // ۳۶۵ روز اخیر (برای روزهای پیاپی)
  List<(String, int, int?)> byCourse = [];
  int goal = 60;
  bool showInfo = true;
  bool loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  DateTime get _today {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  DateTime get _from => _today.subtract(Duration(days: days - 1));

  Future<void> _load() async {
    final db = AppDb.instance;
    var d = range;
    if (range == 0) {
      // شروع ترم جاری؛ اگر تاریخ ندارد ۹۰ روز اخیر
      final t = await db.activeTerm();
      final s = t?.startDate;
      d = s == null
          ? 90
          : _today
                  .difference(DateTime(s.year, s.month, s.day))
                  .inDays
                  .clamp(0, 365) +
              1;
    }
    final from = _today.subtract(Duration(days: d - 1));
    final pd = await db.studyPerDay(from, d);
    final y =
        await db.studyPerDay(_today.subtract(const Duration(days: 364)), 365);
    final c = await db.studyByCourse(from);
    final g = int.tryParse(await db.getSetting('study_goal_min') ?? '') ?? 60;
    if (mounted) {
      setState(() {
        days = d;
        perDay = pd;
        year = y;
        byCourse = c;
        goal = g <= 0 ? 60 : g;
        loaded = true;
      });
    }
  }

  /// روزهای پیاپی تا امروز (امروز اگر هنوز خالی است حساب نمی‌شود)
  int get _streak {
    var s = 0;
    for (var i = year.length - 1; i >= 0; i--) {
      if (year[i] == 0) {
        if (i == year.length - 1) continue;
        break;
      }
      s++;
    }
    return s;
  }

  int get _todayMin => year.isEmpty ? 0 : year.last;

  /// این هفته (از شنبه تا امروز)
  int get _weekMin {
    final n = faWeekdayIndex(DateTime.now()); // ۰ = شنبه
    var s = 0;
    for (var i = 0; i <= n && i < year.length; i++) {
      s += year[year.length - 1 - i];
    }
    return s;
  }

  void _msg(String t) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  Future<void> _editGoal() async {
    final c = TextEditingController(text: '$goal');
    final r = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('هدف روزانه مطالعه'),
        content: TextField(
            controller: c,
            autofocus: true,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'دقیقه در روز')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('انصراف')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, _toInt(c.text)),
              child: const Text('ذخیره')),
        ],
      ),
    );
    c.dispose();
    if (r == null || r <= 0) return;
    await AppDb.instance.setSetting('study_goal_min', '$r');
    _load();
  }

  /// ارقام فارسی را هم می‌پذیرد
  int? _toInt(String s) {
    const fa = '۰۱۲۳۴۵۶۷۸۹';
    final b = StringBuffer();
    for (final ch in s.split('')) {
      final i = fa.indexOf(ch);
      b.write(i >= 0 ? '$i' : ch);
    }
    return int.tryParse(b.toString().trim());
  }

  /// افزودن دستی یک جلسه مطالعه
  Future<void> _addSession() async {
    final courses = await AppDb.instance.allCourses();
    final term = await AppDb.instance.activeTerm();
    // درس‌های ترم جاری اول
    courses.sort((a, b) =>
        (a.termId == term?.id ? 0 : 1).compareTo(b.termId == term?.id ? 0 : 1));
    if (!mounted) return;
    final minC = TextEditingController(text: '30');
    int? courseId;
    var date = DateTime.now();
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Padding(
          padding: EdgeInsets.fromLTRB(
              16, 0, 16, 16 + MediaQuery.of(ctx).viewInsets.bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('ثبت دستی جلسه مطالعه',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              TextField(
                controller: minC,
                autofocus: true,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'مدت (دقیقه)'),
              ),
              const SizedBox(height: 8),
              Wrap(spacing: 6, children: [
                for (final m in [25, 45, 60, 90])
                  ActionChip(
                      label: Text(faNum(m)), onPressed: () => minC.text = '$m'),
              ]),
              const SizedBox(height: 12),
              DropdownButtonFormField<int?>(
                value: courseId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'درس'),
                items: [
                  const DropdownMenuItem(value: null, child: Text('بدون درس')),
                  for (final Course c in courses)
                    DropdownMenuItem(
                        value: c.id,
                        child: Row(children: [
                          CircleAvatar(
                              radius: 6, backgroundColor: Color(c.color)),
                          const SizedBox(width: 8),
                          Expanded(
                              child: Text(c.name,
                                  overflow: TextOverflow.ellipsis)),
                        ])),
                ],
                onChanged: (v) => setS(() => courseId = v),
              ),
              const SizedBox(height: 8),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  onPressed: () async {
                    final d = await showJalaliDatePicker(ctx, initial: date);
                    if (d != null) setS(() => date = d);
                  },
                  icon: const Icon(Icons.event),
                  label: Text(jalaliLong(date)),
                ),
              ),
              const SizedBox(height: 8),
              FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('ثبت')),
            ],
          ),
        ),
      ),
    );
    final m = _toInt(minC.text);
    minC.dispose();
    if (ok != true) return;
    if (m == null || m <= 0 || m > 24 * 60) return _msg('مدت معتبر نیست.');
    final n = DateTime.now();
    await AppDb.instance.addStudy(
        DateTime(date.year, date.month, date.day, n.hour, n.minute)
            .subtract(Duration(minutes: m)),
        m,
        courseId);
    _msg('${faNum(m)} دقیقه مطالعه ثبت شد.');
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final total = perDay.fold(0, (a, b) => a + b);
    final best = perDay.isEmpty ? 0 : perDay.reduce(math.max);
    final avg = days == 0 ? 0 : total ~/ days;
    final courseTotal = byCourse.fold(0, (a, b) => a + b.$2);
    const tileText = TextStyle(fontSize: 15, fontWeight: FontWeight.w800);

    // برای بازه‌های بلند، میله‌ها هفتگی جمع می‌شوند
    final weekly = days > 31;
    final bars = <int>[];
    final labels = <String>[];
    const names = ['ش', 'ی', 'د', 'س', 'چ', 'پ', 'ج'];
    if (weekly) {
      for (var i = 0; i < perDay.length; i += 7) {
        bars.add(perDay.skip(i).take(7).fold(0, (a, b) => a + b));
        labels.add(faNum(i ~/ 7 + 1));
      }
    } else {
      for (var i = 0; i < perDay.length; i++) {
        final d = _from.add(Duration(days: i));
        bars.add(perDay[i]);
        labels.add(days <= 7
            ? names[faWeekdayIndex(d)]
            : (i % 5 == 0 || i == perDay.length - 1 ? faNum(d.day) : ''));
      }
    }
    final barAvg =
        bars.isEmpty ? 0.0 : bars.fold(0, (a, b) => a + b) / bars.length;

    return Scaffold(
      appBar: AppBar(title: const Text('آمار مطالعه'), actions: [
        IconButton(
            tooltip: 'راهنما',
            onPressed: () => setState(() => showInfo = !showInfo),
            icon: const Icon(Icons.info_outline)),
      ]),
      floatingActionButton: FloatingActionButton.extended(
          onPressed: _addSession,
          icon: const Icon(Icons.add),
          label: const Text('ثبت جلسه')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
        children: [
          if (showInfo)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Glass(
                tint: palette[1],
                padding: const EdgeInsets.all(12),
                child: Row(children: [
                  const Expanded(
                    child: Text(
                        'دقیقه‌های مطالعه از جلسه‌های پومودورو جمع می‌شوند؛ '
                        'اگر بدون تایمر خواندی، با «ثبت جلسه» دستی اضافه کن.',
                        style: TextStyle(fontSize: 13)),
                  ),
                  IconButton(
                      onPressed: () => setState(() => showInfo = false),
                      icon: const Icon(Icons.close, size: 18)),
                ]),
              ),
            ),
          SegmentedButton<int>(
            segments: const [
              ButtonSegment(value: 7, label: Text('۷ روز')),
              ButtonSegment(value: 30, label: Text('۳۰ روز')),
              ButtonSegment(value: 0, label: Text('این ترم')),
            ],
            selected: {range},
            onSelectionChanged: (s) {
              setState(() => range = s.first);
              _load();
            },
          ),
          const SizedBox(height: 12),
          // هدف روزانه
          Glass(
            onTap: _editGoal,
            child: Row(children: [
              Ring(
                value: _todayMin / goal,
                color: _todayMin >= goal ? palette[2] : cs.primary,
                size: 78,
                center: Text(
                    '${faNum((math.min(_todayMin / goal, 9.99) * 100).round())}٪',
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w800)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('امروز',
                          style: TextStyle(fontWeight: FontWeight.w700)),
                      Text('${_dur(_todayMin)} از ${_dur(goal)}'),
                      const SizedBox(height: 4),
                      Text(
                          _todayMin >= goal
                              ? 'آفرین! هدف امروز کامل شد 🎉'
                              : 'مانده: ${_dur(goal - _todayMin)} · بزن تا هدف را عوض کنی',
                          style: Theme.of(context).textTheme.bodySmall),
                    ]),
              ),
            ]),
          ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
                child: _tile(Icons.date_range, palette[0], 'این هفته',
                    Text(minutesToText(_weekMin), style: tileText))),
            const SizedBox(width: 10),
            Expanded(
                child: _tile(
                    Icons.local_fire_department_outlined,
                    palette[3],
                    'روزهای پیاپی',
                    CountUp(_streak.toDouble(), style: tileText))),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
                child: _tile(Icons.emoji_events_outlined, palette[6],
                    'بهترین روز', Text(minutesToText(best), style: tileText))),
            const SizedBox(width: 10),
            Expanded(
                child: _tile(Icons.trending_up, palette[2], 'میانگین روزانه',
                    Text(minutesToText(avg), style: tileText))),
          ]),
          const SizedBox(height: 4),
          GlassHeader(weekly ? 'نمودار هفتگی' : 'نمودار روزانه'),
          Glass(
            child: !loaded
                ? const SizedBox(
                    height: 190,
                    child: Center(child: CircularProgressIndicator()))
                : total == 0
                    ? SizedBox(
                        height: 190,
                        child: Center(
                          child:
                              Column(mainAxisSize: MainAxisSize.min, children: [
                            IconBadge(Icons.bar_chart, palette[5]),
                            const SizedBox(height: 10),
                            const Text(
                                'در این بازه مطالعه‌ای ثبت نشده.\nبا پومودورو یا «ثبت جلسه» شروع کن.',
                                textAlign: TextAlign.center),
                          ]),
                        ),
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                            Text(
                                'جمع: ${_dur(total)} · خط‌چین = میانگین ${weekly ? 'هفتگی' : 'روزانه'}',
                                style: Theme.of(context).textTheme.bodySmall),
                            const SizedBox(height: 8),
                            SizedBox(
                              height: 190,
                              child: TweenAnimationBuilder<double>(
                                key: ValueKey('$days$total'),
                                tween: Tween(begin: 0, end: 1),
                                duration: const Duration(milliseconds: 700),
                                curve: Curves.easeOutCubic,
                                builder: (_, t, __) => CustomPaint(
                                  size: Size.infinite,
                                  painter: _BarPainter(
                                    values: bars,
                                    labels: labels,
                                    avg: barAvg,
                                    t: t,
                                    color: cs.primary,
                                    text: cs.onSurface,
                                    highlightLast: !weekly,
                                    showValues: bars.length <= 10,
                                  ),
                                ),
                              ),
                            ),
                          ]),
          ),
          const GlassHeader('به تفکیک درس'),
          if (byCourse.isEmpty)
            const Padding(
                padding: EdgeInsets.all(12),
                child: Text('هنوز جلسه‌ای در این بازه ثبت نشده.')),
          for (final c in byCourse)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Glass(
                padding: const EdgeInsets.all(12),
                radius: 20,
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        CircleAvatar(
                            radius: 6,
                            backgroundColor:
                                c.$3 == null ? Colors.grey : Color(c.$3!)),
                        const SizedBox(width: 8),
                        Expanded(
                            child: Text(c.$1,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600))),
                        Text(_dur(c.$2),
                            style: const TextStyle(fontSize: 12.5)),
                      ]),
                      const SizedBox(height: 8),
                      StripedProgress(
                          value: courseTotal == 0 ? 0 : c.$2 / courseTotal,
                          color: c.$3 == null ? Colors.grey : Color(c.$3!),
                          label: courseTotal == 0
                              ? null
                              : '${faNum((c.$2 * 100 / courseTotal).round())}٪'),
                    ]),
              ),
            ),
        ],
      ),
    );
  }

  Widget _tile(IconData i, Color c, String title, Widget value) => SizedBox(
        height: 130,
        child: PastelTile(icon: i, color: c, title: title, value: value),
      );
}

/// نمودار میله‌ای گرد با مقدار، برجسته‌کردن امروز و خط میانگین
class _BarPainter extends CustomPainter {
  final List<int> values;
  final List<String> labels;
  final double avg;
  final double t; // پیشرفت انیمیشن
  final Color color;
  final Color text;
  final bool highlightLast;
  final bool showValues;
  _BarPainter(
      {required this.values,
      required this.labels,
      required this.avg,
      required this.t,
      required this.color,
      required this.text,
      required this.highlightLast,
      required this.showValues});

  void _text(Canvas c, String s, Offset center, double size, Color col,
      {bool bold = false}) {
    final tp = TextPainter(
      text: TextSpan(
          text: s,
          style: TextStyle(
              fontSize: size,
              color: col,
              fontWeight: bold ? FontWeight.w700 : FontWeight.w400)),
      textDirection: TextDirection.rtl,
    )..layout();
    tp.paint(c, center - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  void paint(Canvas canvas, Size s) {
    if (values.isEmpty) return;
    const labelH = 18.0, topPad = 18.0;
    final chartH = s.height - labelH - topPad;
    final maxV = math.max(values.reduce(math.max), 1);
    final n = values.length;
    final slot = s.width / n;
    final bw = math.min(slot * .62, 28.0);
    for (var i = 0; i < n; i++) {
      // راست‌به‌چپ: اولین روز سمت راست
      final cx = s.width - slot * (i + .5);
      final h = math.max(3.0, chartH * values[i] / maxV * t);
      final last = highlightLast && i == n - 1;
      final r = RRect.fromRectAndRadius(
          Rect.fromLTWH(cx - bw / 2, topPad + chartH - h, bw, h),
          Radius.circular(math.min(bw / 2, 10)));
      canvas.drawRRect(
          r,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.bottomCenter,
              end: Alignment.topCenter,
              colors: last
                  ? [color, color.withOpacity(.7)]
                  : [color.withOpacity(.40), color.withOpacity(.18)],
            ).createShader(r.outerRect));
      if (showValues && values[i] > 0) {
        _text(canvas, faNum(values[i]), Offset(cx, topPad + chartH - h - 9), 10,
            last ? color : text.withOpacity(.7),
            bold: last);
      }
      if (labels[i].isNotEmpty) {
        _text(canvas, labels[i], Offset(cx, s.height - labelH / 2), 10.5,
            last ? color : text.withOpacity(.7),
            bold: last);
      }
    }
    // خط‌چین میانگین
    if (avg > 0) {
      final y = topPad + chartH - chartH * avg / maxV * t;
      final p = Paint()
        ..color = Colors.orange
        ..strokeWidth = 1.5;
      for (double x = 0; x < s.width; x += 8) {
        canvas.drawLine(Offset(x, y), Offset(math.min(x + 4, s.width), y), p);
      }
    }
  }

  @override
  bool shouldRepaint(_BarPainter o) =>
      o.t != t || o.values != values || o.color != color;
}
