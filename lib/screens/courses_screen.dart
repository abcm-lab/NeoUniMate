// «آکادمی» (نسخه ۰.۱۲) — جای تب درس‌ها و ترم:
// چهار تب: نمای کلی / ترم / درس‌ها / ابزارها؛ هر درس با یک لمس باز می‌شود.
// کلاس CoursesScreen برای سازگاری با home_shell نگه داشته شده است.
import 'package:flutter/material.dart';

import '../db/app_db.dart';
import '../models/models.dart';
import '../utils/fa.dart';
import '../settings.dart';
import '../widgets/glass.dart';
import '../tools/exam_countdown.dart';
import '../tools/grade_goal.dart';
import '../tools/grades_report.dart';
import 'course_detail.dart';
import 'tab_settings.dart';
import 'tasks_screen.dart';
import 'item_forms.dart';
import 'terms_screen.dart';

// صفحه درس در فایل جدا است؛ صفحه‌های دیگر آن را از همین فایل می‌گیرند
export 'course_detail.dart' show CourseDetail;

const courseColors = [
  0xFF3F51B5,
  0xFF009688,
  0xFFE91E63,
  0xFFFF9800,
  0xFF673AB7,
  0xFF4CAF50,
  0xFF795548,
  0xFF2196F3,
];

/// نام جدید تب: «آکادمی» (هر دو نام کار می‌کنند)
typedef AcademyScreen = CoursesScreen;

/// کلید تنظیم کلی: هشدار غیبت چند جلسه قبل از سقف مجاز
const absGapKey = 'academy.absGap';

/// تب «آکادمی»: نمای کلی، ترم، درس‌ها، ابزارها
class CoursesScreen extends StatefulWidget {
  /// تب شروع: ۰ نمای کلی، ۱ ترم، ۲ درس‌ها، ۳ ابزارها
  final int initialTab;
  const CoursesScreen({super.key, this.initialTab = 0});

  @override
  State<CoursesScreen> createState() => _CoursesScreenState();
}

/// خلاصه یک ترم برای تب «ترم»
class _TermInfo {
  final Term term;
  final int courses, units;
  final double? gpa;
  _TermInfo(this.term, this.courses, this.units, this.gpa);
}

class _CoursesScreenState extends State<CoursesScreen>
    with SingleTickerProviderStateMixin {
  late final tabs =
      TabController(length: 4, vsync: this, initialIndex: widget.initialTab);
  final search = TextEditingController();
  Term? term;
  List<Course> courses = [];
  Map<int, double?> avgs = {}; // میانگین نمره‌های طول ترم هر درس
  Map<int, int> openTasks = {};
  Map<int, int?> absWarns = {}; // آستانه هشدار هر درس (null = کلی)
  List<_TermInfo> termInfos = [];
  List<int> studyWeek = List.filled(7, 0); // دقیقه مطالعه ۷ روز اخیر
  int upcomingExams = 0, absGap = 1;
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    tabs.dispose();
    search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final db = AppDb.instance;
    final t = await db.activeTerm();
    final c = t == null ? <Course>[] : await db.courses(t.id!);
    final a = <int, double?>{};
    final o = <int, int>{};
    final w = <int, int?>{};
    var exams = 0;
    if (t != null) {
      final g = await db.gradesOfTerm(t.id!);
      for (final x in c) {
        a[x.id!] = gradeAverage(g.where((e) => e.courseId == x.id).toList());
        w[x.id!] = await db.absWarn(x.id!);
      }
      for (final w in await db.assignmentsOfTerm(t.id!, includeDone: false)) {
        o[w.course.id!] = (o[w.course.id!] ?? 0) + 1;
      }
      exams = (await db.examsOfTerm(t.id!, onlyUpcoming: true)).length;
    }
    // خلاصه همه ترم‌ها (معدل هر ترم با نمره نهایی یا میانگین)
    final infos = <_TermInfo>[];
    for (final tt in await db.terms()) {
      final cs = tt.id == t?.id ? c : await db.courses(tt.id!);
      infos.add(_TermInfo(
          tt,
          cs.length,
          cs.fold<int>(0, (s, x) => s + x.units),
          weightedAverage(cs.map((x) => (
                grade: x.grade ?? (tt.id == t?.id ? a[x.id] : null),
                units: x.units
              )))));
    }
    final now = DateTime.now();
    final week = await db.studyPerDay(now.subtract(const Duration(days: 6)), 7);
    final gap = int.tryParse(await db.getSetting(absGapKey) ?? '') ?? 1;
    if (mounted) {
      setState(() {
        term = t;
        courses = c;
        avgs = a;
        openTasks = o;
        absWarns = w;
        termInfos = infos;
        studyWeek = week;
        upcomingExams = exams;
        absGap = gap;
        loading = false;
      });
    }
  }

  Future<void> _open(Widget page) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => page));
    _load();
  }

  /// نمره هر درس: اول نمره نهایی، وگرنه میانگین نمره‌های طول ترم
  double? _gradeOf(Course c) => c.grade ?? avgs[c.id];

  int _warnOf(Course c) => absWarnOf(c, absWarns[c.id], absGap);

  double? _termProgress() {
    final a = term?.startDate, b = term?.endDate;
    if (a == null || b == null || !b.isAfter(a)) return null;
    return (DateTime.now().difference(a).inMinutes / b.difference(a).inMinutes)
        .clamp(0.0, 1.0);
  }

  List<Course> get _sorted {
    final l = [...courses];
    if (appSettings.courseSort == 1) {
      l.sort((a, b) => a.name.compareTo(b.name));
    } else if (appSettings.courseSort == 2) {
      l.sort((a, b) => b.units.compareTo(a.units));
    }
    return l;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('آکادمی'),
              if (term != null)
                Text(term!.name,
                    style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context).colorScheme.onSurfaceVariant)),
            ]),
        actions: [
          IconButton(
            tooltip: 'تکالیف و امتحان‌ها',
            icon: const Icon(Icons.assignment_outlined),
            onPressed: () => _open(const TasksScreen()),
          ),
          IconButton(
            tooltip: 'تنظیمات این بخش',
            icon: const Icon(Icons.tune),
            onPressed: _settings,
          ),
        ],
        bottom: TabBar(controller: tabs, tabs: const [
          Tab(icon: Icon(Icons.dashboard_outlined, size: 20), text: 'نمای کلی'),
          Tab(icon: Icon(Icons.layers_outlined, size: 20), text: 'ترم'),
          Tab(icon: Icon(Icons.menu_book_outlined, size: 20), text: 'درس‌ها'),
          Tab(icon: Icon(Icons.calculate_outlined, size: 20), text: 'ابزارها'),
        ]),
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(controller: tabs, children: [
              _wrap(_overview()),
              _wrap(_termTab()),
              _wrap(_listTab()),
              _wrap(_toolsTab()),
            ]),
    );
  }

  /// هر تب: فهرست تنبل با کشیدن برای تازه‌سازی
  Widget _wrap(List<Widget> children) => RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 40),
          children: children,
        ),
      );

  /// تنظیمات آکادمی: مرتب‌سازی (تنظیمات قبلی) + هشدار غیبت کلی
  Future<void> _settings() async {
    await showTabSettings(context, 'courses');
    if (!mounted) return;
    final r = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('هشدار غیبت (برای همه درس‌ها)',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                const Text(
                    'چند جلسه مانده به سقف مجاز غیبت هشدار بدهم؟ '
                    'هر درس می‌تواند آستانه خودش را هم داشته باشد.',
                    style: TextStyle(fontSize: 12.5)),
                const SizedBox(height: 10),
                Wrap(spacing: 8, children: [
                  for (final g in const [0, 1, 2, 3])
                    ChoiceChip(
                        label: Text(g == 0 ? 'روی سقف' : '${faNum(g)} جلسه قبل'),
                        selected: absGap == g,
                        onSelected: (_) => Navigator.pop(ctx, g)),
                ]),
              ]),
        ),
      ),
    );
    if (r == null) return;
    await AppDb.instance.setSetting(absGapKey, '$r');
    _load();
  }

  Widget _noTerm() => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(children: [
          const Text('هنوز ترمی نساختی. ترم را همین‌جا بساز تا درس‌ها به آن وصل شوند.',
              textAlign: TextAlign.center),
          const SizedBox(height: 12),
          FilledButton.icon(
              onPressed: () => _open(const TermForm()),
              icon: const Icon(Icons.add),
              label: const Text('ترم جدید')),
        ]),
      );

  // ---------- کارت خلاصه ترم ----------
  Widget _termSummary() {
    final cs = Theme.of(context).colorScheme;
    final units = courses.fold<int>(0, (s, c) => s + c.units);
    final avg = weightedAverage(
        courses.map((c) => (grade: _gradeOf(c), units: c.units)));
    final tp = _termProgress();
    Widget stat(String v, String l) => Expanded(
          child: Column(children: [
            Text(v,
                style:
                    const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
            Text(l, style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
          ]),
        );
    return Glass(
      tint: cs.primary,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(term!.name,
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w800)),
                  Text(
                      '${faNum(courses.length)} درس · ${faNum(units)} واحد — ترم جاری',
                      style: TextStyle(
                          fontSize: 12, color: cs.onSurfaceVariant)),
                ]),
          ),
          _badge('جاری', palette[2]),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          stat(avg == null ? '—' : faDouble(avg), 'معدل وزنی'),
          stat(faNum(units), 'واحد'),
          stat(faNum(courses.length), 'درس'),
          stat(tp == null ? '—' : '${faNum((tp * 100).round())}٪', 'پیشرفت'),
        ]),
        if (tp != null) ...[
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
                value: tp, minHeight: 6, color: cs.primary),
          ),
          const SizedBox(height: 6),
          Text(
              '${faNum(term!.endDate!.difference(DateTime.now()).inDays.clamp(0, 9999))} روز تا پایان ترم',
              style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant)),
        ],
      ]),
    );
  }

  Widget _badge(String t, Color c) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration: BoxDecoration(
            color: c.withOpacity(.14),
            border: Border.all(color: c.withOpacity(.4)),
            borderRadius: BorderRadius.circular(20)),
        child: Text(t,
            style: TextStyle(
                fontSize: 11.5, fontWeight: FontWeight.w700, color: c)),
      );

  Color _gradeColor(double? g) => g == null
      ? Theme.of(context).colorScheme.onSurfaceVariant
      : g >= 17
          ? palette[2]
          : g >= 12
              ? palette[6]
              : palette[8];

  // ---------- تب ۱: نمای کلی ----------
  List<Widget> _overview() {
    if (term == null) return [_noTerm()];
    final cs = Theme.of(context).colorScheme;
    final open = openTasks.values.fold<int>(0, (a, b) => a + b);
    return [
      _termSummary(),
      GlassHeader('درس‌های این ترم',
          action: 'مدیریت', onAction: () => tabs.animateTo(2)),
      if (courses.isEmpty)
        _emptyCourses()
      else
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              mainAxisExtent: 112),
          itemCount: courses.length,
          itemBuilder: (_, i) => _gridCard(_sorted[i]),
        ),
      const SizedBox(height: 12),
      Glass(
        onTap: () => _open(const TasksScreen()),
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          IconBadge(Icons.assignment_outlined, palette[3], size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('تکالیف و امتحان‌ها',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                  Text(
                      '${faNum(open)} تکلیف باز · ${faNum(upcomingExams)} امتحان پیش رو',
                      style: TextStyle(
                          fontSize: 12, color: cs.onSurfaceVariant)),
                ]),
          ),
          const Icon(Icons.chevron_left),
        ]),
      ),
      const SizedBox(height: 12),
      _weekRecap(),
    ];
  }

  Widget _emptyCourses() => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(children: [
          const Text('هنوز درسی اضافه نکردی.'),
          const SizedBox(height: 8),
          FilledButton.tonalIcon(
              onPressed: () => _open(CourseForm(termId: term!.id!)),
              icon: const Icon(Icons.add),
              label: const Text('درس جدید')),
        ]),
      );

  /// کارت کوچک درس در شبکه نمای کلی
  Widget _gridCard(Course c) {
    final cs = Theme.of(context).colorScheme;
    final col = Color(c.color);
    final g = _gradeOf(c);
    final warn = c.absences >= _warnOf(c);
    return Glass(
      tint: col,
      radius: 20,
      padding: const EdgeInsets.all(12),
      onTap: () => _open(CourseDetail(course: c)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(color: col, shape: BoxShape.circle)),
          const SizedBox(width: 6),
          Expanded(
            child: Text(c.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style:
                    const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800)),
          ),
        ]),
        const SizedBox(height: 3),
        Text(
            [
              if (c.teacher?.isNotEmpty == true) c.teacher!,
              '${faNum(c.units)} واحد'
            ].join(' · '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
        const Spacer(),
        Row(children: [
          _badge(g == null ? '—' : faDouble(g), _gradeColor(g)),
          const Spacer(),
          if (warn)
            Icon(Icons.warning_amber_rounded, size: 14, color: palette[8]),
          Text(' غیبت ${faNum(c.absences)}/${faNum(c.maxAbsences)}',
              style: TextStyle(
                  fontSize: 11,
                  color: warn ? palette[8] : cs.onSurfaceVariant)),
        ]),
      ]),
    );
  }

  /// مرور هفتگی: دقیقه‌های مطالعه ۷ روز اخیر (از پومودورو و ثبت دستی)
  Widget _weekRecap() {
    final cs = Theme.of(context).colorScheme;
    final maxV = studyWeek.fold<int>(1, (a, b) => b > a ? b : a);
    final total = studyWeek.fold<int>(0, (a, b) => a + b);
    final best = studyWeek.indexOf(studyWeek.reduce((a, b) => a > b ? a : b));
    final now = DateTime.now();
    final days =
        List.generate(7, (i) => now.subtract(Duration(days: 6 - i)));
    return Glass(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('مرور هفتگی آکادمی',
            style: TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        SizedBox(
          height: 70,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: List.generate(7, (i) {
              final h = studyWeek[i] / maxV;
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Container(
                          height: 4 + 46 * h,
                          decoration: BoxDecoration(
                              color: i == 6
                                  ? cs.primary
                                  : cs.primary.withOpacity(.35),
                              borderRadius: BorderRadius.circular(5)),
                        ),
                        const SizedBox(height: 4),
                        Text(weekDays[faWeekdayIndex(days[i])].substring(0, 1),
                            style: const TextStyle(fontSize: 10.5)),
                      ]),
                ),
              );
            }),
          ),
        ),
        const SizedBox(height: 8),
        Text(
            total == 0
                ? 'این هفته جلسه مطالعه‌ای ثبت نشده (از پومودورو یا آمار مطالعه).'
                : 'میانگین مطالعه: ${minutesLabel(total ~/ 7)} در روز — بهترین روز: ${weekDays[faWeekdayIndex(days[best])]}',
            style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
      ]),
    );
  }

  // ---------- تب ۲: ترم ----------
  List<Widget> _termTab() {
    final cs = Theme.of(context).colorScheme;
    // معدل کل: همه درس‌های نمره‌دار همه ترم‌ها
    final graded = termInfos.where((t) => t.gpa != null && t.units > 0);
    final u = graded.fold<int>(0, (s, t) => s + t.units);
    final total = u == 0
        ? null
        : graded.fold<double>(0, (s, t) => s + t.gpa! * t.units) / u;
    return [
      if (term != null) _termSummary() else _noTerm(),
      GlassHeader('ترم‌های من',
          action: '+ ترم جدید', onAction: () => _open(const TermForm())),
      for (final t in termInfos)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Glass(
            radius: 20,
            padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
            onTap: () => _termMenu(t.term),
            child: Row(children: [
              Icon(
                  t.term.isActive
                      ? Icons.check_circle
                      : t.term.archived
                          ? Icons.inventory_2_outlined
                          : Icons.radio_button_unchecked,
                  color: t.term.isActive ? palette[2] : cs.onSurfaceVariant),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(t.term.name,
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                      Text(
                          '${faNum(t.courses)} درس · ${faNum(t.units)} واحد'
                          '${t.term.isActive ? ' · جاری' : t.term.archived ? ' · بایگانی' : ''}',
                          style: TextStyle(
                              fontSize: 12, color: cs.onSurfaceVariant)),
                    ]),
              ),
              Text(t.gpa == null ? '—' : faDouble(t.gpa!),
                  style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                      color: _gradeColor(t.gpa))),
              const Icon(Icons.more_vert, size: 18),
            ]),
          ),
        ),
      if (termInfos.isNotEmpty) ...[
        const SizedBox(height: 6),
        Glass(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Expanded(
                  child: Text('معدل کل',
                      style: TextStyle(fontWeight: FontWeight.w700))),
              Text(total == null ? '—' : faDouble(total),
                  style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: _gradeColor(total))),
            ]),
            Text('${faNum(u)} واحد نمره‌دار در ${faNum(graded.length)} ترم',
                style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
            const SizedBox(height: 10),
            // نوار معدل هر ترم
            for (final t in termInfos.reversed.where((t) => t.gpa != null))
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(children: [
                  SizedBox(
                      width: 90,
                      child: Text(t.term.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12))),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                          value: t.gpa! / 20,
                          minHeight: 8,
                          color: _gradeColor(t.gpa)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(faDouble(t.gpa!), style: const TextStyle(fontSize: 12)),
                ]),
              ),
          ]),
        ),
        const SizedBox(height: 8),
        TextButton.icon(
            onPressed: () => _open(const TermsScreen()),
            icon: const Icon(Icons.settings_outlined, size: 18),
            label: const Text('مدیریت کامل ترم‌ها (ویرایش، بایگانی، حذف)')),
      ],
    ];
  }

  Future<void> _termMenu(Term t) async {
    final v = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(t.name, style: const TextStyle(fontWeight: FontWeight.w700)),
          if (!t.isActive)
            ListTile(
                leading: const Icon(Icons.check_circle_outline),
                title: const Text('ترم جاری شود'),
                onTap: () => Navigator.pop(ctx, 'active')),
          ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('ویرایش ترم'),
              onTap: () => Navigator.pop(ctx, 'edit')),
          ListTile(
              leading: const Icon(Icons.inventory_2_outlined),
              title: Text(t.archived ? 'خروج از بایگانی' : 'بایگانی'),
              onTap: () => Navigator.pop(ctx, 'archive')),
        ]),
      ),
    );
    if (v == null) return;
    final db = AppDb.instance;
    switch (v) {
      case 'active':
        await db.setActiveTerm(t.id!);
      case 'edit':
        await _open(TermForm(term: t));
        return;
      case 'archive':
        await db.setArchived(t.id!, !t.archived);
    }
    _load();
  }

  // ---------- تب ۳: درس‌ها ----------
  List<Widget> _listTab() {
    if (term == null) return [_noTerm()];
    final cs = Theme.of(context).colorScheme;
    final q = search.text.trim();
    final list = _sorted
        .where((c) =>
            q.isEmpty ||
            c.name.contains(q) ||
            (c.teacher ?? '').contains(q) ||
            (c.code ?? '').contains(q))
        .toList();
    return [
      Row(children: [
        Expanded(
          child: SizedBox(
            height: 44,
            child: TextField(
              controller: search,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                  isDense: true,
                  hintText: 'جستجوی درس…',
                  prefixIcon: Icon(Icons.search, size: 20)),
            ),
          ),
        ),
        const SizedBox(width: 8),
        FilledButton.icon(
            onPressed: () => _open(CourseForm(termId: term!.id!)),
            icon: const Icon(Icons.add),
            label: const Text('درس')),
      ]),
      const SizedBox(height: 12),
      if (courses.isEmpty) _emptyCourses(),
      for (final c in list)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Glass(
            radius: 20,
            padding: const EdgeInsets.all(12),
            onTap: () => _open(CourseDetail(course: c)),
            child: Row(children: [
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                    color: Color(c.color),
                    borderRadius: BorderRadius.circular(14)),
                child: Text(c.name.isEmpty ? '?' : c.name.characters.first,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w700)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(c.name,
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                      Text(
                          [
                            if (c.teacher?.isNotEmpty == true) c.teacher!,
                            '${faNum(c.units)} واحد',
                            if ((openTasks[c.id] ?? 0) > 0)
                              '${faNum(openTasks[c.id]!)} کار باز',
                          ].join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 12, color: cs.onSurfaceVariant)),
                      if (appSettings.courseShowAbsence && c.absences > 0) ...[
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                              minHeight: 5,
                              value: (c.absences / c.maxAbsences.clamp(1, 99))
                                  .clamp(0.0, 1.0),
                              color: c.absences >= _warnOf(c)
                                  ? palette[8]
                                  : Color(c.color)),
                        ),
                      ],
                    ]),
              ),
              const SizedBox(width: 8),
              Column(children: [
                Text(_gradeOf(c) == null ? '—' : faDouble(_gradeOf(c)!),
                    style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                        color: _gradeColor(_gradeOf(c)))),
                Text('غیبت ${faNum(c.absences)}',
                    style: TextStyle(
                        fontSize: 11,
                        color: c.absences >= _warnOf(c)
                            ? palette[8]
                            : cs.onSurfaceVariant)),
              ]),
            ]),
          ),
        ),
      if (courses.isNotEmpty && list.isEmpty)
        const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: Text('درسی با این نام پیدا نشد'))),
    ];
  }

  // ---------- تب ۴: ابزارها ----------
  List<Widget> _toolsTab() {
    final tools = [
      (Icons.track_changes, 'شبیه‌ساز نمره و معدل هدف',
          'برای معدل هدف چه نمره‌ای لازم است؟', () => _open(const GradeGoalScreen())),
      (Icons.calculate_outlined, 'محاسبه معدل وزنی', 'نمره × وزن هر بخش',
          () => _open(const WeightedGpaScreen())),
      (Icons.insights_outlined, 'پیش‌بینی ترم', 'بر اساس نمره‌های طول ترم',
          () => _open(const GradesReportScreen(forecast: true))),
      (Icons.alarm_outlined, 'یادآور امتحان', 'شمارش معکوس و یادآور',
          () => _open(const ExamCountdownScreen())),
      (Icons.bar_chart_outlined, 'گزارش نمرات', 'نمودار نمره‌ها و ترم‌ها',
          () => _open(const GradesReportScreen())),
      (Icons.assignment_outlined, 'تکالیف و امتحان‌ها', 'همه کارهای ترم',
          () => _open(const TasksScreen())),
    ];
    return [
      Text('ابزارهای آکادمی — هرکدام مخصوص همین بخش:',
          style: TextStyle(
              fontSize: 12.5,
              color: Theme.of(context).colorScheme.onSurfaceVariant)),
      const SizedBox(height: 10),
      GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 1.3,
        children: [
          for (final (i, t) in tools.indexed)
            PastelTile(
                icon: t.$1,
                color: palette[i % palette.length],
                title: t.$2,
                subtitle: t.$3,
                onTap: t.$4),
        ],
      ),
    ];
  }
}

/// متن کوتاه دقیقه: «۴۵ دقیقه» یا «۲٫۴ ساعت»
String minutesLabel(int m) => m < 60
    ? '${faNum(m)} دقیقه'
    : '${faNum((m / 60).toStringAsFixed(1).replaceAll('.', '٫'))} ساعت';

/// زمان‌های ثابت کلاس در هفته
class SessionsSection extends StatefulWidget {
  final Course course;
  const SessionsSection({super.key, required this.course});

  @override
  State<SessionsSection> createState() => _SessionsSectionState();
}

class _SessionsSectionState extends State<SessionsSection> {
  List<ClassSession> sessions = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final s = await AppDb.instance.sessionsOf(widget.course.id!);
    if (mounted) setState(() => sessions = s);
  }

  Future<void> _edit([ClassSession? s]) async {
    final r = await showModalBottomSheet<ClassSession>(
      context: context,
      isScrollControlled: true,
      builder: (_) => SessionSheet(courseId: widget.course.id!, session: s),
    );
    if (r != null) {
      await AppDb.instance.saveSession(r);
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    const parity = ['هر هفته', 'هفته‌های فرد', 'هفته‌های زوج'];
    final col = Color(widget.course.color);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
      children: [
        const Text('روز و ساعت کلاس را ثبت کن تا در برنامه هفتگی، تقویم و یادآورها بیاید.'),
        const SizedBox(height: 14),
        ...sessions.map((s) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Glass(
                tint: col,
                onTap: () => _edit(s),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Row(children: [
                  IconBadge(Icons.schedule, col, size: 42),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(weekDays[s.weekday],
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700)),
                          Text(
                              '${minutesToText(s.startMin)} تا ${minutesToText(s.endMin)} • ${parity[s.weekParity]}'),
                        ]),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () async {
                      await AppDb.instance.deleteSession(s.id!);
                      _load();
                    },
                  ),
                ]),
              ),
            )),
        const SizedBox(height: 6),
        FilledButton.tonalIcon(
            onPressed: () => _edit(),
            icon: const Icon(Icons.add),
            label: const Text('افزودن زمان کلاس')),
      ],
    );
  }
}

/// تکالیف یا امتحان‌های یک درس
class CourseTasks extends StatefulWidget {
  final Course course;
  final bool exams;
  const CourseTasks({super.key, required this.course, required this.exams});

  @override
  State<CourseTasks> createState() => _CourseTasksState();
}

class _CourseTasksState extends State<CourseTasks> {
  List<Assignment> assignments = [];
  List<Exam> examList = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final db = AppDb.instance;
    final a = await db.assignmentsOf(widget.course.id!);
    final e = await db.examsOf(widget.course.id!);
    if (mounted) {
      setState(() {
        assignments = a;
        examList = e;
      });
    }
  }

  Future<void> _editAssignment([Assignment? a]) async {
    final r = await showModalBottomSheet<Assignment>(
        context: context,
        isScrollControlled: true,
        builder: (_) => AssignmentSheet(
            courses: [widget.course], courseId: widget.course.id, item: a));
    if (r != null) {
      await AppDb.instance.saveAssignment(r);
      _load();
    }
  }

  Future<void> _editExam([Exam? e]) async {
    final r = await showModalBottomSheet<Exam>(
        context: context,
        isScrollControlled: true,
        builder: (_) => ExamSheet(
            courses: [widget.course], courseId: widget.course.id, item: e));
    if (r != null) {
      await AppDb.instance.saveExam(r);
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isExam = widget.exams;
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => isExam ? _editExam() : _editAssignment(),
        icon: const Icon(Icons.add),
        label: Text(isExam ? 'امتحان' : 'تکلیف'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 100),
        children: [
          if (isExam && examList.isEmpty)
            const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: Text('امتحانی ثبت نشده.'))),
          if (!isExam && assignments.isEmpty)
            const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: Text('تکلیفی نیست 👌'))),
          if (isExam)
            ...examList.map((e) => ExamTile(
                  e: e,
                  onTap: () => _editExam(e),
                  onDelete: () async {
                    if (await confirmDelete(context, 'این امتحان حذف شود؟')) {
                      await AppDb.instance.deleteExam(e.id!);
                      _load();
                    }
                  },
                ))
          else
            ...assignments.map((a) => AssignmentTile(
                  a: a,
                  onToggle: (v) async {
                    await AppDb.instance.saveAssignment(a.copyWith(done: v));
                    _load();
                  },
                  onTap: () => _editAssignment(a),
                  onDelete: () async {
                    if (await confirmDelete(
                        context, 'تکلیف «${a.title}» حذف شود؟')) {
                      await AppDb.instance.deleteAssignment(a.id!);
                      _load();
                    }
                  },
                )),
        ],
      ),
    );
  }
}

/// فرم افزودن/ویرایش درس
class CourseForm extends StatefulWidget {
  final int termId;
  final Course? course;
  const CourseForm({super.key, required this.termId, this.course});

  @override
  State<CourseForm> createState() => _CourseFormState();
}

class _CourseFormState extends State<CourseForm> {
  final _key = GlobalKey<FormState>();
  late final name = TextEditingController(text: widget.course?.name);
  late final code = TextEditingController(text: widget.course?.code);
  late final units =
      TextEditingController(text: widget.course?.units.toString() ?? '');
  late final teacher = TextEditingController(text: widget.course?.teacher);
  late final contact =
      TextEditingController(text: widget.course?.teacherContact);
  late final book = TextEditingController(text: widget.course?.book);
  late int color = widget.course?.color ?? courseColors.first;
  late final maxAbs =
      TextEditingController(text: (widget.course?.maxAbsences ?? 3).toString());

  Future<void> _save() async {
    if (!_key.currentState!.validate()) return;
    final c = Course(
      id: widget.course?.id,
      termId: widget.termId,
      name: name.text.trim(),
      code: code.text.trim(),
      units: int.tryParse(units.text.trim()) ?? 0,
      teacher: teacher.text.trim(),
      teacherContact: contact.text.trim(),
      book: book.text.trim(),
      color: color,
      grade: widget.course?.grade,
      absences: widget.course?.absences ?? 0,
      maxAbsences: int.tryParse(maxAbs.text.trim()) ?? 3,
    );
    final id = await AppDb.instance.saveCourse(c);
    if (!mounted) return;
    Navigator.pop(
        context,
        Course(
            id: id,
            termId: c.termId,
            name: c.name,
            code: c.code,
            units: c.units,
            teacher: c.teacher,
            teacherContact: c.teacherContact,
            book: c.book,
            color: c.color,
            grade: c.grade,
            absences: c.absences,
            maxAbsences: c.maxAbsences));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
          title: Text(widget.course == null ? 'درس جدید' : 'ویرایش درس')),
      body: Form(
        key: _key,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: name,
              decoration: const InputDecoration(labelText: 'نام درس *'),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'نام درس لازم است' : null,
            ),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                  child: TextFormField(
                      controller: code,
                      decoration: const InputDecoration(labelText: 'کد درس'))),
              const SizedBox(width: 12),
              SizedBox(
                  width: 100,
                  child: TextFormField(
                      controller: units,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'واحد'))),
            ]),
            const SizedBox(height: 12),
            TextFormField(
                controller: teacher,
                decoration: const InputDecoration(labelText: 'استاد')),
            const SizedBox(height: 12),
            TextFormField(
                controller: contact,
                decoration: const InputDecoration(
                    labelText: 'راه ارتباطی استاد',
                    hintText: 'ایمیل، شماره، گروه...')),
            const SizedBox(height: 12),
            TextFormField(
                controller: book,
                decoration:
                    const InputDecoration(labelText: 'کتاب یا منبع اصلی')),
            const SizedBox(height: 12),
            TextFormField(
                controller: maxAbs,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'حد مجاز غیبت')),
            const SizedBox(height: 16),
            const Text('رنگ درس'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: courseColors
                  .map((c) => GestureDetector(
                        onTap: () => setState(() => color = c),
                        child: CircleAvatar(
                          backgroundColor: Color(c),
                          child: color == c
                              ? const Icon(Icons.check, color: Colors.white)
                              : null,
                        ),
                      ))
                  .toList(),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
                onPressed: _save,
                icon: const Icon(Icons.save),
                label: const Text('ذخیره')),
          ],
        ),
      ),
    );
  }
}

/// برگه پایین برای انتخاب روز و ساعت کلاس
class SessionSheet extends StatefulWidget {
  final int courseId;
  final ClassSession? session;
  const SessionSheet({super.key, required this.courseId, this.session});

  @override
  State<SessionSheet> createState() => _SessionSheetState();
}

class _SessionSheetState extends State<SessionSheet> {
  late int weekday = widget.session?.weekday ?? 0;
  late int start = widget.session?.startMin ?? 8 * 60;
  late int end = widget.session?.endMin ?? 10 * 60;
  late int parity = widget.session?.weekParity ?? 0;

  Future<void> _pickTime(bool isStart) async {
    final m = isStart ? start : end;
    final t = await showTimePicker(
        context: context,
        initialTime: TimeOfDay(hour: m ~/ 60, minute: m % 60));
    if (t != null) {
      setState(() {
        final v = t.hour * 60 + t.minute;
        if (isStart) {
          start = v;
          if (end <= start) end = start + 90;
        } else {
          end = v;
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
          16, 16, 16, 16 + MediaQuery.of(context).viewInsets.bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('زمان کلاس', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: List.generate(
                7,
                (i) => ChoiceChip(
                      label: Text(weekDays[i]),
                      selected: weekday == i,
                      onSelected: (_) => setState(() => weekday = i),
                    )),
          ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
                child: OutlinedButton(
                    onPressed: () => _pickTime(true),
                    child: Text('شروع ${minutesToText(start)}'))),
            const SizedBox(width: 12),
            Expanded(
                child: OutlinedButton(
                    onPressed: () => _pickTime(false),
                    child: Text('پایان ${minutesToText(end)}'))),
          ]),
          const SizedBox(height: 12),
          SegmentedButton<int>(
            segments: const [
              ButtonSegment(value: 0, label: Text('هر هفته')),
              ButtonSegment(value: 1, label: Text('فرد')),
              ButtonSegment(value: 2, label: Text('زوج')),
            ],
            selected: {parity},
            onSelectionChanged: (s) => setState(() => parity = s.first),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: end > start
                ? () => Navigator.pop(
                    context,
                    ClassSession(
                        id: widget.session?.id,
                        courseId: widget.courseId,
                        weekday: weekday,
                        startMin: start,
                        endMin: end,
                        weekParity: parity))
                : null,
            child: const Text('ثبت'),
          ),
        ],
      ),
    );
  }
}
