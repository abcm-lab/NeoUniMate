import 'dart:async';

import 'package:flutter/material.dart';
import '../widgets/weather_card.dart';

import '../settings.dart';

import '../db/app_db.dart';
import '../theme/app_theme.dart';
import '../models/models.dart';
import '../utils/fa.dart';
import 'item_forms.dart' show priorityColors;
import 'settings_screen.dart';
import 'tools_screen.dart';
import 'search_screen.dart';
import '../tools/time_hub.dart';
import '../widgets/anim.dart';
import '../widgets/glass.dart';
import '../tools/daily_hub.dart';
import '../tools/exam_countdown.dart';

/// داشبورد: تاریخ و ساعت، ترم جاری، کلاس‌های امروز و کلاس بعدی
class DashboardScreen extends StatefulWidget {
  final ValueChanged<int>? onNavigate; // رفتن به یک تب دیگر
  const DashboardScreen({super.key, this.onNavigate});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  Term? term;
  List<SessionView> today = [];
  int courseCount = 0;
  double? avg;
  List<WithCourse<Assignment>> deadlines = [];
  List<WithCourse<Exam>> exams = [];
  List<WithCourse<Assignment>> allOpen = [];
  List<WithCourse<Exam>> allExams = [];
  int noteCount = 0;
  List<Todo> todos = [];
  int studyToday = 0, studyWeek = 0;
  bool loading = true;
  DateTime now = DateTime.now();
  Timer? clock;

  @override
  void initState() {
    super.initState();
    _load();
    // ساعت هر ۳۰ ثانیه به‌روز می‌شود
    clock = Timer.periodic(const Duration(seconds: 30),
        (_) => setState(() => now = DateTime.now()));
  }

  @override
  void dispose() {
    clock?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final t = await AppDb.instance.activeTerm();
    var list = <SessionView>[];
    var count = 0;
    double? a;
    var dl = <WithCourse<Assignment>>[];
    var ex = <WithCourse<Exam>>[];
    var open = <WithCourse<Assignment>>[];
    var upEx = <WithCourse<Exam>>[];
    final nc = await AppDb.instance.noteCount();
    final td = await AppDb.instance.todosFor(DateTime.now());
    final st = await AppDb.instance
        .studyPerDay(DateTime.now().subtract(const Duration(days: 6)), 7);
    if (t != null) {
      final db = AppDb.instance;
      final limit = DateTime.now().add(const Duration(days: 7));
      open = await db.assignmentsOfTerm(t.id!, includeDone: false);
      dl = open.where((w) => w.item.deadline.isBefore(limit)).toList();
      upEx = await db.examsOfTerm(t.id!, onlyUpcoming: true);
      ex = upEx.take(3).toList();
      final cs = await db.courses(t.id!);
      a = weightedAverage(cs.map((c) => (grade: c.grade, units: c.units)));
      final all = await AppDb.instance.sessionsOfTerm(t.id!);
      final wd = faWeekdayIndex(DateTime.now());
      list = all.where((s) => s.session.weekday == wd).toList();
      count = cs.length;
    }
    if (!mounted) return;
    setState(() {
      term = t;
      today = list;
      courseCount = count;
      avg = a;
      deadlines = dl;
      exams = ex;
      allOpen = open;
      allExams = upEx;
      noteCount = nc;
      todos = td;
      studyToday = st.last;
      studyWeek = st.fold<int>(0, (a, b) => a + b);
      loading = false;
    });
  }

  String _greeting() {
    final h = now.hour;
    if (h < 5) return 'شب بخیر';
    if (h < 12) return 'صبح بخیر';
    if (h < 17) return 'ظهر بخیر';
    if (h < 20) return 'عصر بخیر';
    return 'شب بخیر';
  }

  Future<void> _push(Widget page) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => page));
    _load();
  }

  /// درصد گذشته از ترم (اگر تاریخ شروع و پایان ثبت شده باشد)
  double? _termProgress() {
    final a = term?.startDate, b = term?.endDate;
    if (a == null || b == null || !b.isAfter(a)) return null;
    return (now.difference(a).inMinutes / b.difference(a).inMinutes)
        .clamp(0.0, 1.0);
  }

  String _termLeft() {
    final b = term!.endDate!;
    final d = b.difference(now).inDays;
    return d <= 0 ? 'ترم تمام شد' : '${faNum(d)} روز مانده';
  }

  /// تعداد کارها (مهلت + امتحان) در هر یک از ۷ روز آینده
  List<int> _weekLoad() {
    final base = DateTime(now.year, now.month, now.day);
    final load = List.filled(7, 0);
    void add(DateTime d) {
      final i = DateTime(d.year, d.month, d.day).difference(base).inDays;
      if (i >= 0 && i < 7) load[i]++;
    }

    for (final w in allOpen) {
      add(w.item.deadline);
    }
    for (final w in allExams) {
      add(w.item.date);
    }
    return load;
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final nowMin = now.hour * 60 + now.minute;
    final upcoming = today.where((s) => s.session.endMin > nowMin).toList();
    final live =
        upcoming.where((s) => s.session.startMin <= nowMin).firstOrNull;
    final next = live ?? upcoming.firstOrNull;

    final sections = <String, List<Widget> Function()>{
      'stats': () => [
            const SizedBox(height: 12),
            // کاشی‌های آمار
            Row(children: [
              _tile(palette[0], Icons.class_outlined, 'کلاس امروز',
                  faNum(today.length), () => widget.onNavigate?.call(0),
                  count: today.length.toDouble()),
              const SizedBox(width: 10),
              _tile(palette[3], Icons.assignment_outlined, 'کار باز',
                  faNum(allOpen.length), () => widget.onNavigate?.call(1),
                  count: allOpen.length.toDouble()),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              _tile(
                  palette[4],
                  Icons.quiz_outlined,
                  'امتحان بعدی',
                  allExams.isEmpty ? '—' : countdown(allExams.first.item.date),
                  () => _push(const ExamCountdownScreen()),
                  small: allExams.isNotEmpty),
              const SizedBox(width: 10),
              _tile(
                  palette[2],
                  Icons.grade_outlined,
                  'معدل',
                  avg == null ? '—' : faDouble(avg!),
                  () => widget.onNavigate?.call(1),
                  count: avg,
                  decimals: 2),
            ]),
            const SizedBox(height: 10),
          ],
      'study': () => [
            // مطالعه (از پومودورو)
            Glass(
              onTap: () => _push(const TimeHubScreen()),
              child: Row(children: [
                IconBadge(Icons.local_fire_department_rounded, palette[3]),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('مطالعه امروز: ${faNum(studyToday)} دقیقه',
                            style:
                                const TextStyle(fontWeight: FontWeight.w700)),
                        Text('۷ روز اخیر: ${faNum(studyWeek)} دقیقه',
                            style: TextStyle(
                                fontSize: 12, color: cs.onSurfaceVariant)),
                      ]),
                ),
                ArrowDot(color: palette[3], solid: true),
              ]),
            ),
          ],
      'todos': () => [
            // کارهای روزانه
            GlassHeader('کارهای امروز', action: 'همه', onAction: () async {
              await Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const DailyHubScreen()));
              _load();
            }),
            Glass(
              onTap: () async {
                await Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const DailyHubScreen()));
                _load();
              },
              child: todos.isEmpty
                  ? const Row(children: [
                      Icon(Icons.add_task),
                      SizedBox(width: 10),
                      Text('یک کار برای امروز بنویس'),
                    ])
                  : Column(children: [
                      StripedProgress(
                          value:
                              todos.where((t) => t.done).length / todos.length,
                          label:
                              '${faNum(todos.where((t) => t.done).length)}/${faNum(todos.length)}'),
                      const SizedBox(height: 6),
                      ...todos.take(4).map((t) => InkWell(
                            onTap: () async {
                              await AppDb.instance
                                  .saveTodo(t.copyWith(done: !t.done));
                              _load();
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 5),
                              child: Row(children: [
                                Icon(
                                    t.done
                                        ? Icons.check_circle
                                        : Icons.radio_button_unchecked,
                                    size: 22,
                                    color: t.done ? cs.primary : cs.outline),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(t.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                          decoration: t.done
                                              ? TextDecoration.lineThrough
                                              : null)),
                                ),
                              ]),
                            ),
                          )),
                    ]),
            ),
          ],
      'week': () => [
            // نمودار بار کاری هفته
            const GlassHeader('بار کاری ۷ روز آینده'),
            Card(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
                child: _WeekChart(load: _weekLoad(), start: now),
              ),
            ),
          ],
      'classes': () => [
            GlassHeader('کلاس‌های امروز',
                action: 'برنامه', onAction: () => widget.onNavigate?.call(0)),
            if (today.isEmpty)
              const EmptyHint(Icons.celebration_outlined, 'امروز کلاس نداری.')
            else
              ...today.map((s) {
                final done = s.session.endMin <= nowMin;
                final isLive = s == live;
                return Opacity(
                  opacity: done ? 0.45 : 1,
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(children: [
                        Container(
                            width: 6,
                            height: 44,
                            decoration: BoxDecoration(
                                color: Color(s.course.color),
                                borderRadius: BorderRadius.circular(4))),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(s.course.name,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700)),
                              Text(
                                  '${minutesToText(s.session.startMin)} تا ${minutesToText(s.session.endMin)}'
                                  '${s.course.teacher != null && s.course.teacher!.isNotEmpty ? ' • ${s.course.teacher}' : ''}',
                                  style: TextStyle(
                                      fontSize: 13,
                                      color: cs.onSurfaceVariant)),
                            ],
                          ),
                        ),
                        if (isLive)
                          _badge('در حال برگزاری', Colors.green)
                        else if (s == next)
                          _badge('بعدی', cs.primary),
                      ]),
                    ),
                  ),
                );
              }),
          ],
      'deadlines': () => [
            GlassHeader('مهلت‌های نزدیک',
                action: 'همه', onAction: () => widget.onNavigate?.call(1)),
            if (deadlines.isEmpty)
              const EmptyHint(Icons.task_alt, 'مهلت نزدیکی نداری.')
            else
              ...deadlines.map((w) => Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor:
                            priorityColors[w.item.priority].withOpacity(.15),
                        child: Icon(Icons.flag,
                            color: priorityColors[w.item.priority], size: 20),
                      ),
                      title: Text(w.item.title,
                          style: const TextStyle(fontWeight: FontWeight.w500)),
                      subtitle: Text(
                          '${w.course.name} • ${countdown(w.item.deadline)}',
                          style: TextStyle(
                              color: w.item.deadline.isBefore(now)
                                  ? Colors.red
                                  : null)),
                      trailing: IconButton(
                        tooltip: 'انجام شد',
                        icon: const Icon(Icons.check_circle_outline),
                        onPressed: () async {
                          await AppDb.instance
                              .saveAssignment(w.item.copyWith(done: true));
                          _load();
                        },
                      ),
                    ),
                  )),
          ],
      'exams': () => [
            if (exams.isNotEmpty) ...[
              const GlassHeader('امتحان‌های پیش رو'),
              ...exams.map((w) => Card(
                    child: ListTile(
                      leading: CircleAvatar(
                          backgroundColor:
                              Color(w.course.color).withOpacity(.2),
                          child: Icon(Icons.quiz_outlined,
                              color: Color(w.course.color))),
                      title: Text('${w.item.type} • ${w.course.name}'),
                      subtitle: Text(jalaliWithTime(w.item.date)),
                      trailing: _badge(countdown(w.item.date), cs.primary),
                    ),
                  )),
            ],
          ],
      'notes': () => [
            if (noteCount > 0) ...[
              const SizedBox(height: 10),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.sticky_note_2_outlined),
                  title: Text('${faNum(noteCount)} یادداشت'),
                  trailing: const Icon(Icons.chevron_left),
                  onTap: () => widget.onNavigate?.call(3),
                ),
              ),
            ],
          ],
    };

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: stagger(<Widget>[
          // سربرگ: سلام و تاریخ
          Row(children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_greeting(),
                      style: const TextStyle(
                          fontSize: 26, fontWeight: FontWeight.w700)),
                  Text(jalaliLong(now),
                      style: TextStyle(color: cs.onSurfaceVariant)),
                ],
              ),
            ),
            CircleBtn(Icons.search, tooltip: 'جستجو', onTap: () async {
              await Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const SearchScreen()));
              _load();
            }),
            const SizedBox(width: 8),
            CircleBtn(Icons.settings_outlined, tooltip: 'تنظیمات',
                onTap: () async {
              await Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const SettingsScreen()));
              _load();
            }),
          ]),
          const SizedBox(height: 16),
          // کارت آب‌وهوا و ساعت (مثل ماک‌آپ)
          const WeatherCard(),
          const SizedBox(height: 16),
          // کارت اصلی گرادیانی: ساعت و کلاس بعدی
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: heroGradient(context),
              borderRadius: BorderRadius.circular(28),
              boxShadow: [
                BoxShadow(
                    color:
                        Theme.of(context).colorScheme.primary.withOpacity(.35),
                    blurRadius: 24,
                    offset: const Offset(0, 10)),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Text(minutesToText(nowMin),
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 44,
                          fontWeight: FontWeight.w700)),
                  const Spacer(),
                  if (term != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                          color: Colors.white24,
                          borderRadius: BorderRadius.circular(20)),
                      child: Text(term!.name,
                          style: const TextStyle(color: Colors.white)),
                    ),
                ]),
                if (_termProgress() != null) ...[
                  const SizedBox(height: 8),
                  Row(children: [
                    const Text('پیشرفت ترم',
                        style: TextStyle(color: Colors.white70, fontSize: 12)),
                    const Spacer(),
                    Text(_termLeft(),
                        style: const TextStyle(
                            color: Colors.white70, fontSize: 12)),
                  ]),
                  const SizedBox(height: 4),
                  StripedProgress(
                      value: _termProgress()!,
                      color: Colors.white,
                      label: '${faNum((_termProgress()! * 100).round())}٪'),
                ],
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                      color: Colors.white.withOpacity(.14),
                      borderRadius: BorderRadius.circular(18)),
                  child: Row(children: [
                    Icon(live != null ? Icons.sensors : Icons.schedule,
                        color: Colors.white),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        term == null
                            ? 'از تنظیمات یک ترم بساز تا شروع کنیم.'
                            : next == null
                                ? 'امروز کلاس دیگه‌ای نداری 🌿'
                                : live != null
                                    ? 'الان: ${next.course.name} تا ${minutesToText(next.session.endMin)}'
                                    : 'بعدی: ${next.course.name} • ${minutesToText(next.session.startMin)}',
                        style: const TextStyle(
                            color: Colors.white, fontWeight: FontWeight.w500),
                      ),
                    ),
                  ]),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          // ابزارهای اخیر (یا پیش‌فرض‌ها اگر هنوز چیزی باز نشده)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
            child: Text(
                appSettings.recentTools.isEmpty
                    ? 'دسترسی سریع'
                    : 'ابزارهای اخیر',
                style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
          SizedBox(
            height: 96,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final (i, t) in _recentTools().indexed)
                  _quickTool(t, palette[i % palette.length]),
                _quick(Icons.apps_rounded, 'همه', () => const ToolsScreen(),
                    const Color(0xFF64748B)),
              ],
            ),
          ),
          if (loading)
            const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()))
          else if (term != null) ...[
            for (final id in appSettings.dashOrder)
              if (!appSettings.dashHidden.contains(id)) ...sections[id]!(),
          ],
        ]),
      ),
    );
  }

  List<AppTool> _recentTools() {
    final ids = appSettings.recentTools.isEmpty
        ? ['time', 'daily', 'cards', 'calc', 'money']
        : appSettings.recentTools;
    return ids.map(ToolsScreen.byId).whereType<AppTool>().take(6).toList();
  }

  Widget _quickTool(AppTool t, Color c) => _quick(t.icon, t.title, t.page, c,
      onOpen: () => appSettings.touchTool(t.id));

  Widget _quick(
      IconData icon, String label, Widget Function() page, Color color,
      {VoidCallback? onOpen}) {
    return Padding(
      padding: const EdgeInsets.only(left: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () async {
          onOpen?.call();
          await Navigator.push(
              context, MaterialPageRoute(builder: (_) => page()));
          _load();
        },
        child: SizedBox(
          width: 64,
          child: Column(children: [
            IconBadge(icon, color, size: 54),
            const SizedBox(height: 6),
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12)),
          ]),
        ),
      ),
    );
  }

  Widget _badge(String text, Color c) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
            color: c.withOpacity(.14), borderRadius: BorderRadius.circular(12)),
        child: Text(text,
            style:
                TextStyle(color: c, fontSize: 12, fontWeight: FontWeight.w700)),
      );

  Widget _tile(
      Color bg, IconData icon, String label, String value, VoidCallback onTap,
      {bool small = false, double? count, int decimals = 0}) {
    final color = bg;
    return Expanded(
      child: SizedBox(
        height: 150,
        child: PastelTile(
          icon: icon,
          color: color,
          title: label,
          onTap: onTap,
          value: count != null
              ? CountUp(count,
                  decimals: decimals,
                  style: const TextStyle(
                      fontSize: 28, fontWeight: FontWeight.w700))
              : Text(value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: small ? 18 : 28, fontWeight: FontWeight.w700)),
        ),
      ),
    );
  }
}

/// نمودار ستونی ساده (بدون کتابخانه) برای ۷ روز
class _WeekChart extends StatelessWidget {
  final List<int> load;
  final DateTime start;
  const _WeekChart({required this.load, required this.start});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final maxV = load.fold<int>(1, (m, v) => v > m ? v : m);
    const short = ['ش', 'ی', 'د', 'س', 'چ', 'پ', 'ج'];
    return SizedBox(
      height: 150,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: List.generate(7, (i) {
          final day = start.add(Duration(days: i));
          final v = load[i];
          final h = 8 + 92 * (v / maxV);
          return Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (v > 0)
                  Text(faNum(v),
                      style: const TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 500),
                  curve: Curves.easeOutCubic,
                  height: h,
                  margin: const EdgeInsets.symmetric(horizontal: 6),
                  decoration: BoxDecoration(
                    color: i == 0
                        ? cs.primary
                        : cs.primary.withOpacity(v == 0 ? .12 : .35),
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                const SizedBox(height: 6),
                Text(short[faWeekdayIndex(day)],
                    style: TextStyle(
                        fontWeight: i == 0 ? FontWeight.w700 : null,
                        color: i == 0 ? cs.primary : cs.onSurfaceVariant)),
              ],
            ),
          );
        }),
      ),
    );
  }
}
