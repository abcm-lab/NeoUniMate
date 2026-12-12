import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../db/app_db.dart';
import '../models/models.dart';
import '../services/reminders.dart';
import '../utils/fa.dart';

/// تایمر پومودورو: تمرکز / استراحت کوتاه / استراحت بلند
/// زمان پایان ذخیره می‌شود، پس اگر برنامه کوتاه بسته شود هم درست حساب می‌کند.
class PomodoroScreen extends StatelessWidget {
  const PomodoroScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('پومودورو')),
      body: const PomodoroBody());
}

/// بدنه پومودورو بدون Scaffold (برای جاسازی در زبانه‌ها)
class PomodoroBody extends StatefulWidget {
  const PomodoroBody({super.key});

  @override
  State<PomodoroBody> createState() => _PomodoroBodyState();
}

class _PomodoroBodyState extends State<PomodoroBody>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true; // با عوض کردن زبانه تایمر از بین نرود

  static const modes = [
    ('تمرکز', 25),
    ('استراحت کوتاه', 5),
    ('استراحت بلند', 15)
  ];
  int mode = 0;
  late Duration total = Duration(minutes: modes[0].$2);
  late Duration left = total;
  DateTime? endAt; // null = متوقف
  Timer? ticker;
  int doneFocus = 0;
  List<Course> courses = [];
  int? courseId; // مطالعه برای کدام درس
  List<int> week = List.filled(7, 0); // دقیقه مطالعه ۷ روز اخیر

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final db = AppDb.instance;
    final t = await db.activeTerm();
    final c = t == null ? <Course>[] : await db.courses(t.id!);
    final w = await db.studyPerDay(
        DateTime.now().subtract(const Duration(days: 6)), 7);
    if (mounted) {
      setState(() {
        courses = c;
        week = w;
      });
    }
  }

  @override
  void dispose() {
    ticker?.cancel();
    super.dispose();
  }

  void _setMode(int m, {int? minutes}) {
    ticker?.cancel();
    if (endAt != null) Reminders.instance.cancelPomodoro();
    setState(() {
      mode = m;
      total = Duration(minutes: minutes ?? modes[m].$2);
      left = total;
      endAt = null;
    });
  }

  void _start() {
    endAt = DateTime.now().add(left);
    Reminders.instance.schedulePomodoro(endAt!, mode == 0);
    ticker?.cancel();
    ticker = Timer.periodic(const Duration(milliseconds: 250), (_) => _tick());
    setState(() {});
  }

  void _pause() {
    ticker?.cancel();
    Reminders.instance.cancelPomodoro();
    setState(() => endAt = null);
  }

  void _tick() {
    final l = endAt!.difference(DateTime.now());
    if (l <= Duration.zero) {
      ticker?.cancel();
      HapticFeedback.vibrate();
      SystemSound.play(SystemSoundType.alert);
      final wasFocus = mode == 0;
      if (wasFocus) {
        doneFocus++;
        // ثبت در آمار مطالعه
        AppDb.instance
            .addStudy(DateTime.now().subtract(total), total.inMinutes, courseId)
            .then((_) => _loadData());
      }
      endAt = null; // اعلان خودش نمایش داده می‌شود
      // بعد از تمرکز استراحت؛ هر ۴ تمرکز یک استراحت بلند
      _setMode(wasFocus ? (doneFocus % 4 == 0 ? 2 : 1) : 0);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(
                wasFocus ? 'آفرین! وقت استراحته ☕' : 'بریم سراغ تمرکز 💪')));
      }
      return;
    }
    setState(() => left = l);
  }

  String _fmt(Duration d) {
    final s = (d.inMilliseconds / 1000).ceil();
    return faNum(
        '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}');
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final cs = Theme.of(context).colorScheme;
    final running = endAt != null;
    final progress = total.inMilliseconds == 0
        ? 0.0
        : 1 - left.inMilliseconds / total.inMilliseconds;
    return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SegmentedButton<int>(
            showSelectedIcon: false,
            segments: List.generate(
                3, (i) => ButtonSegment(value: i, label: Text(modes[i].$1))),
            selected: {mode},
            onSelectionChanged: (s) => _setMode(s.first),
          ),
          const SizedBox(height: 32),
          Center(
            child: SizedBox(
              width: 240,
              height: 240,
              child: CustomPaint(
                painter:
                    _Ring(progress, cs.primary, cs.primary.withOpacity(.12)),
                child: Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(_fmt(left),
                        style: const TextStyle(
                            fontSize: 54, fontWeight: FontWeight.w700)),
                    Text(modes[mode].$1,
                        style: TextStyle(color: cs.onSurfaceVariant)),
                  ]),
                ),
              ),
            ),
          ),
          const SizedBox(height: 28),
          Row(children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _setMode(mode, minutes: total.inMinutes),
                icon: const Icon(Icons.restart_alt),
                label: const Text('از نو'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: FilledButton.icon(
                onPressed: running ? _pause : _start,
                icon: Icon(running ? Icons.pause : Icons.play_arrow),
                label: Text(running ? 'توقف' : 'شروع'),
              ),
            ),
          ]),
          const SizedBox(height: 16),
          // تغییر مدت
          if (!running)
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              children: [15, 25, 45, 60]
                  .map((m) => ChoiceChip(
                        label: Text('${faNum(m)} دقیقه'),
                        selected: total.inMinutes == m,
                        onSelected: (_) => _setMode(mode, minutes: m),
                      ))
                  .toList(),
            ),
          if (courses.isNotEmpty) ...[
            const SizedBox(height: 16),
            DropdownButtonFormField<int?>(
              value: courseId,
              decoration: const InputDecoration(
                  labelText: 'برای کدام درس؟',
                  prefixIcon: Icon(Icons.menu_book_outlined)),
              items: [
                const DropdownMenuItem(value: null, child: Text('عمومی')),
                ...courses.map(
                    (c) => DropdownMenuItem(value: c.id, child: Text(c.name))),
              ],
              onChanged: running ? null : (v) => setState(() => courseId = v),
            ),
          ],
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                      'مطالعه ۷ روز اخیر: ${faNum(week.fold<int>(0, (a, b) => a + b))} دقیقه',
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 12),
                  SizedBox(height: 90, child: _StudyBars(week)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Center(
              child: Text('تمرکزهای کامل این جلسه: ${faNum(doneFocus)}',
                  style: TextStyle(color: cs.onSurfaceVariant))),
          const SizedBox(height: 8),
          Center(
            child: Text(
                'اگر از برنامه بیرون بروی، پایان زمان با اعلان خبر داده می‌شود.',
                style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
          ),
        ],
      );
  }
}

/// حلقه پیشرفت
class _Ring extends CustomPainter {
  final double p;
  final Color fg, bg;
  _Ring(this.p, this.fg, this.bg);

  @override
  void paint(Canvas c, Size s) {
    final r = Rect.fromLTWH(10, 10, s.width - 20, s.height - 20);
    final base = Paint()
      ..color = bg
      ..style = PaintingStyle.stroke
      ..strokeWidth = 16;
    final arc = Paint()
      ..color = fg
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 16;
    c.drawArc(r, 0, 2 * pi, false, base);
    c.drawArc(r, -pi / 2, 2 * pi * p.clamp(0, 1), false, arc);
  }

  @override
  bool shouldRepaint(_Ring o) => o.p != p || o.fg != fg;
}

/// نمودار ستونی ساده مطالعه روزانه
class _StudyBars extends StatelessWidget {
  final List<int> data;
  const _StudyBars(this.data);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final maxV = data.fold<int>(1, (a, b) => b > a ? b : a);
    final today = DateTime.now();
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: List.generate(data.length, (i) {
        final day = today.subtract(Duration(days: data.length - 1 - i));
        return Expanded(
          child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: data[i] / maxV),
              duration: Duration(milliseconds: 500 + i * 60),
              curve: Curves.easeOutCubic,
              builder: (_, v, __) => Container(
                height: 4 + 56 * v,
                margin: const EdgeInsets.symmetric(horizontal: 6),
                decoration: BoxDecoration(
                  color: i == data.length - 1
                      ? cs.primary
                      : cs.primary.withOpacity(.35),
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(weekDays[faWeekdayIndex(day)].substring(0, 1),
                style: const TextStyle(fontSize: 12)),
          ]),
        );
      }),
    );
  }
}
