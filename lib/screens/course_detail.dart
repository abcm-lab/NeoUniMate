// صفحه هر درس در «آکادمی» (نسخه ۰.۱۲):
// چهار نما با یک لمس — نمای درس / نمرات (درصد وزنی + شبیه‌ساز) /
// غیبت (هشدار آستانه + نمودار هفتگی) / فایل‌های لینک‌شده.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../db/app_db.dart';
import '../models/models.dart';
import '../utils/fa.dart';
import '../widgets/glass.dart';
import 'course_extras.dart';
import 'course_files.dart';
import 'course_grades.dart';
import 'courses_screen.dart';
import 'terms_screen.dart' show confirmDelete;

/// آستانه هشدار غیبت یک درس:
/// مقدار اختصاصی درس، وگرنه «سقف مجاز منهای فاصله کلی»
int absWarnOf(Course c, int? own, int gap) =>
    own ?? math.max(1, c.maxAbsences - gap);

class CourseDetail extends StatefulWidget {
  final Course course;

  /// نمای شروع: ۰ درس، ۱ نمرات، ۲ غیبت، ۳ فایل‌ها
  final int initialView;
  const CourseDetail({super.key, required this.course, this.initialView = 0});

  @override
  State<CourseDetail> createState() => _CourseDetailState();
}

class _CourseDetailState extends State<CourseDetail> {
  late Course course = widget.course;
  late int view = widget.initialView;
  int sessions = 0, assignOpen = 0, exams = 0, files = 0, links = 0;
  List<GradeEntry> grades = [];
  List<Attendance> attendance = [];
  double? target;
  int? ownWarn; // آستانه اختصاصی این درس
  int gap = 1; // تنظیم کلی آکادمی
  String termName = '';

  // شبیه‌ساز: درصد وزن بخش باقی‌مانده و نمره فرضی آن
  double simPct = .4, simScore = 15;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final db = AppDb.instance;
    final id = course.id!;
    final c = await db.courseById(id);
    final s = await db.sessionsOf(id);
    final a = await db.assignmentsOf(id);
    final e = await db.examsOf(id);
    final f = await db.filesOf(id);
    final l = await db.linksOf(id);
    final g = await db.gradesOf(id);
    final at = await db.attendanceOf(id);
    final t = await db.courseTarget(id);
    final w = await db.absWarn(id);
    final gp = int.tryParse(await db.getSetting(absGapKey) ?? '') ?? 1;
    final terms = await db.terms();
    if (!mounted) return;
    setState(() {
      if (c != null) course = c;
      sessions = s.length;
      assignOpen = a.where((x) => !x.done).length;
      exams = e.where((x) => x.date.isAfter(DateTime.now())).length;
      files = f.length;
      links = l.length;
      grades = g;
      attendance = at;
      target = t;
      ownWarn = w;
      gap = gp;
      termName =
          terms.where((x) => x.id == course.termId).map((x) => x.name).firstOrNull ?? '';
      // اگر پایان‌ترم ثبت شده، شبیه‌ساز با وزن کمتر شروع شود
      if (g.any((x) => x.kind == 'پایان‌ترم')) simPct = .2;
    });
  }

  Future<void> _push(String title, Widget body) async {
    await Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => Scaffold(
                  appBar: AppBar(title: Text('$title • ${course.name}')),
                  body: body,
                )));
    _load();
  }

  Widget _scroll(Widget child) => ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 40), children: [child]);

  double? get _avg => gradeAverage(grades);
  double? get _shown => course.grade ?? _avg;
  int get _warn => absWarnOf(course, ownWarn, gap);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final g = _shown;
    return Scaffold(
      appBar: AppBar(
        title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(course.name, style: const TextStyle(fontSize: 17)),
              Text(
                  [
                    if (course.teacher?.isNotEmpty == true) course.teacher!,
                    '${faNum(course.units)} واحد',
                  ].join(' · '),
                  style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
            ]),
        actions: [
          if (g != null)
            Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                    color: palette[2].withOpacity(.14),
                    borderRadius: BorderRadius.circular(20)),
                child: Text(faDouble(g),
                    style: TextStyle(
                        fontWeight: FontWeight.w800, color: palette[2])),
              ),
            ),
          PopupMenuButton<String>(
            onSelected: (v) async {
              if (v == 'edit') {
                final updated = await Navigator.push<Course>(
                    context,
                    MaterialPageRoute(
                        builder: (_) =>
                            CourseForm(termId: course.termId, course: course)));
                if (updated != null) _load();
              } else if (v == 'del') {
                final ok = await confirmDelete(
                    context, 'درس «${course.name}» و همه کارهایش حذف شود؟');
                if (ok) {
                  await AppDb.instance.deleteCourse(course.id!);
                  if (context.mounted) Navigator.pop(context);
                }
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'edit', child: Text('ویرایش مشخصات')),
              PopupMenuItem(value: 'del', child: Text('حذف درس')),
            ],
          ),
        ],
      ),
      body: Column(children: [
        // نوار چهار نما
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: SizedBox(
            width: double.infinity,
            child: SegmentedButton<int>(
              showSelectedIcon: false,
              style: const ButtonStyle(
                  visualDensity: VisualDensity.compact,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap),
              segments: const [
                ButtonSegment(value: 0, label: Text('درس')),
                ButtonSegment(value: 1, label: Text('نمرات')),
                ButtonSegment(value: 2, label: Text('غیبت')),
                ButtonSegment(value: 3, label: Text('فایل‌ها')),
              ],
              selected: {view},
              onSelectionChanged: (s) => setState(() => view = s.first),
            ),
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
              children: switch (view) {
                1 => _gradesView(),
                2 => _absView(),
                3 => [FilesSection(courseId: course.id!)],
                _ => _overview(),
              },
            ),
          ),
        ),
      ]),
    );
  }

  // ---------- نمای درس ----------
  List<Widget> _overview() {
    final cs = Theme.of(context).colorScheme;
    final col = Color(course.color);
    final g = _shown;
    final over = course.absences >= course.maxAbsences;
    final warn = !over && course.absences >= _warn;
    final items = [
      (Icons.schedule, 'زمان کلاس',
          sessions == 0 ? 'تعیین نشده' : '${faNum(sessions)} جلسه در هفته',
          () => _push('زمان کلاس', SessionsSection(course: course))),
      (Icons.assignment_outlined, 'تکالیف',
          assignOpen == 0 ? 'کار بازی نیست' : '${faNum(assignOpen)} کار باز',
          () => _push('تکالیف', CourseTasks(course: course, exams: false))),
      (Icons.quiz_outlined, 'امتحان‌ها',
          exams == 0 ? 'امتحان پیش رو نیست' : '${faNum(exams)} پیش رو',
          () => _push('امتحان‌ها', CourseTasks(course: course, exams: true))),
      (Icons.link, 'لینک‌ها', links == 0 ? 'لینکی نیست' : '${faNum(links)} لینک',
          () => _push('لینک‌ها', _scroll(LinksSection(courseId: course.id!)))),
    ];
    return [
      Glass(
        tint: col,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Ring(
              value: (g ?? 0) / 20,
              color: col,
              size: 70,
              center: Text(g == null ? '—' : faDouble(g),
                  style: const TextStyle(fontWeight: FontWeight.w800)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(course.grade != null ? 'نمره نهایی' : 'پیش‌بینی فعلی',
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    Text(
                        course.grade != null
                            ? 'از کارنامه ثبت شده'
                            : grades.isEmpty
                                ? 'هنوز نمره‌ای ثبت نشده'
                                : 'بر اساس ${faNum(grades.length)} نمره با وزن هرکدام',
                        style: TextStyle(
                            fontSize: 12, color: cs.onSurfaceVariant)),
                    if (target != null)
                      Text('هدف: ${faDouble(target!)}',
                          style: TextStyle(fontSize: 12, color: col)),
                  ]),
            ),
          ]),
          const SizedBox(height: 10),
          Wrap(spacing: 6, runSpacing: 6, children: [
            if (course.code?.isNotEmpty == true) _pill('کد ${faNum(course.code!)}'),
            _pill('${faNum(course.units)} واحد'),
            if (termName.isNotEmpty) _pill('اتصال به: $termName'),
          ]),
        ]),
      ),
      if (over || warn) ...[
        const SizedBox(height: 10),
        _warnBox(over),
      ],
      const SizedBox(height: 10),
      Glass(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('اقدامات سریع', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            ActionChip(
                avatar: const Icon(Icons.bar_chart, size: 16),
                label: Text('نمرات (${faNum(grades.length)})'),
                onPressed: () => setState(() => view = 1)),
            ActionChip(
                avatar: const Icon(Icons.how_to_reg_outlined, size: 16),
                label: Text('غیبت ${faNum(course.absences)}/${faNum(course.maxAbsences)}'),
                onPressed: () => setState(() => view = 2)),
            ActionChip(
                avatar: const Icon(Icons.folder_outlined, size: 16),
                label: Text('فایل‌ها (${faNum(files)})'),
                onPressed: () => setState(() => view = 3)),
          ]),
        ]),
      ),
      const SizedBox(height: 10),
      Glass(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Column(children: [
          _info(Icons.contact_phone_outlined, 'راه ارتباطی استاد',
              course.teacherContact),
          Divider(height: 1, color: cs.outlineVariant.withOpacity(.4)),
          _info(Icons.menu_book_outlined, 'کتاب / منبع', course.book),
        ]),
      ),
      const GlassHeader('بخش‌های درس'),
      GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 1.45,
        children: [
          for (final (i, it) in items.indexed)
            PastelTile(
              icon: it.$1,
              color: palette[(i + 1) % palette.length],
              title: it.$2,
              subtitle: it.$3,
              onTap: it.$4,
            ),
        ],
      ),
    ];
  }

  Widget _pill(String t) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration: BoxDecoration(
            border: Border.all(
                color: Theme.of(context).colorScheme.outlineVariant),
            borderRadius: BorderRadius.circular(20)),
        child: Text(t, style: const TextStyle(fontSize: 11.5)),
      );

  Widget _warnBox(bool over) {
    final c = over ? palette[8] : palette[6];
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          color: c.withOpacity(.12),
          border: Border.all(color: c.withOpacity(.4)),
          borderRadius: BorderRadius.circular(16)),
      child: Row(children: [
        Icon(Icons.warning_amber_rounded, color: c),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
              over
                  ? 'به سقف مجاز غیبت رسیدی (${faNum(course.maxAbsences)} جلسه) — حق حذف در خطر است.'
                  : 'غیبت به آستانه هشدار رسید: ${faNum(course.absences)} از ${faNum(course.maxAbsences)}. '
                      '${faNum(course.maxAbsences - course.absences)} جلسه دیگر جا داری.',
              style: TextStyle(fontSize: 12.5, color: c)),
        ),
      ]),
    );
  }

  Widget _info(IconData icon, String label, String? value) => ListTile(
        dense: true,
        leading: Icon(icon),
        title: Text(label, style: const TextStyle(fontSize: 12.5)),
        subtitle: Text(value == null || value.isEmpty ? '—' : value,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
        trailing: value == null || value.isEmpty
            ? null
            : IconButton(
                tooltip: 'کپی',
                icon: const Icon(Icons.copy, size: 18),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: value));
                  ScaffoldMessenger.of(context)
                      .showSnackBar(const SnackBar(content: Text('کپی شد')));
                },
              ),
      );

  // ---------- نمرات با درصد وزنی + شبیه‌ساز ----------
  List<Widget> _gradesView() {
    final cs = Theme.of(context).colorScheme;
    final col = Color(course.color);
    final sumW = grades.fold<double>(0, (s, e) => s + e.weight);
    final sumSW = grades.fold<double>(0, (s, e) => s + e.on20 * e.weight);
    // وزن بخش باقی‌مانده طوری که سهمش simPct از کل باشد
    final remW = sumW <= 0 ? 1.0 : sumW * simPct / (1 - simPct);
    final simResult = (sumSW + simScore * remW) / (sumW + remW);
    double? need;
    if (target != null) need = (target! * (sumW + remW) - sumSW) / remW;
    final manage = FilledButton.tonalIcon(
        onPressed: () => _push(
            'نمره‌ها', GradesSection(course: course, onChanged: _load)),
        icon: const Icon(Icons.edit_note),
        label: const Text('ثبت و ویرایش نمره‌ها، هدف و نمره نهایی'));
    return [
      Glass(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('جزئیات نمرات — با درصد وزنی',
              style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          if (grades.isEmpty)
            Text('هنوز نمره‌ای ثبت نشده. نمره‌ها را با نوع و ضریب ثبت کن.',
                style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant)),
          for (final g in grades) ...[
            Row(children: [
              Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                      color: gradeKindColor(g.kind), shape: BoxShape.circle)),
              const SizedBox(width: 6),
              Expanded(
                  child: Text(g.title.isEmpty ? g.kind : '${g.kind} — ${g.title}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w600))),
              Text('${faNum((g.weight / sumW * 100).round())}٪',
                  style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
              const SizedBox(width: 10),
              SizedBox(
                width: 44,
                child: Text(faDouble(g.on20),
                    textAlign: TextAlign.end,
                    style: const TextStyle(fontWeight: FontWeight.w800)),
              ),
            ]),
            const SizedBox(height: 4),
            ClipRRect(
              borderRadius: BorderRadius.circular(5),
              child: LinearProgressIndicator(
                  value: g.on20 / 20,
                  minHeight: 6,
                  color: gradeKindColor(g.kind)),
            ),
            const SizedBox(height: 10),
          ],
          if (grades.isNotEmpty)
            Row(children: [
              Expanded(
                  child: Text('معدل فعلی درس (وزنی)',
                      style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant))),
              Text(faDouble(_avg!),
                  style: TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 16, color: palette[2])),
            ]),
          if (course.grade != null)
            Text('نمره نهایی کارنامه: ${faDouble(course.grade!)}',
                style: const TextStyle(fontSize: 12.5)),
          const SizedBox(height: 10),
          SizedBox(width: double.infinity, child: manage),
        ]),
      ),
      const SizedBox(height: 10),
      // شبیه‌ساز معدل درس
      Glass(
        tint: col,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('شبیه‌ساز معدل درس',
              style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(
              grades.isEmpty
                  ? 'بدون نمره ثبت‌شده، نتیجه همان نمره فرضی است.'
                  : 'اگر بخش باقی‌مانده (مثلاً پایان‌ترم) این سهم را داشته باشد و این نمره را بگیری:',
              style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
          const SizedBox(height: 8),
          if (grades.isNotEmpty)
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final p in const [.2, .3, .4, .5, .6])
                ChoiceChip(
                    label: Text('سهم ${faNum((p * 100).round())}٪'),
                    selected: (simPct - p).abs() < .01,
                    onSelected: (_) => setState(() => simPct = p)),
            ]),
          const SizedBox(height: 6),
          Row(children: [
            const Text('نمره فرضی', style: TextStyle(fontSize: 12.5)),
            Expanded(
              child: Slider(
                value: simScore,
                min: 0,
                max: 20,
                divisions: 80,
                label: faDouble(simScore),
                onChanged: (v) => setState(() => simScore = v),
              ),
            ),
            Text(faDouble(simScore),
                style: const TextStyle(fontWeight: FontWeight.w700)),
          ]),
          Wrap(spacing: 6, children: [
            for (final x in const [10.0, 12.0, 15.0, 17.5, 20.0])
              ActionChip(
                  label: Text(faNum(x % 1 == 0 ? x.toInt() : x)),
                  onPressed: () => setState(() => simScore = x)),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            const Expanded(
                child: Text('معدل درس می‌شود:',
                    style: TextStyle(fontWeight: FontWeight.w600))),
            Text(faDouble(simResult),
                style: TextStyle(
                    fontSize: 22, fontWeight: FontWeight.w800, color: col)),
          ]),
          if (need != null && grades.isNotEmpty)
            Text(
                need <= 0
                    ? 'به هدف ${faDouble(target!)} رسیده‌ای، حتی با صفر در بخش باقی‌مانده.'
                    : need > 20
                        ? 'با این سهم، رسیدن به هدف ${faDouble(target!)} ممکن نیست.'
                        : 'برای هدف ${faDouble(target!)} باید دست‌کم ${faDouble(need)} بگیری.',
                style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant)),
        ]),
      ),
    ];
  }

  // ---------- غیبت با هشدار آستانه ----------
  List<Widget> _absView() {
    final cs = Theme.of(context).colorScheme;
    final over = course.absences >= course.maxAbsences;
    final warn = course.absences >= _warn;
    final cells = math.max(course.maxAbsences, course.absences);
    final badgeC = over ? palette[8] : warn ? palette[6] : palette[2];
    return [
      Glass(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Expanded(
                child: Text('غیبت‌ها', style: TextStyle(fontWeight: FontWeight.w700))),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
              decoration: BoxDecoration(
                  color: badgeC.withOpacity(.14),
                  borderRadius: BorderRadius.circular(20)),
              child: Text('${faNum(course.absences)} از ${faNum(course.maxAbsences)}',
                  style: TextStyle(fontWeight: FontWeight.w700, color: badgeC)),
            ),
          ]),
          const SizedBox(height: 10),
          // هر خانه یک جلسه غیبت مجاز؛ قرمز = غیبت ثبت‌شده
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (var i = 0; i < cells; i++)
              Container(
                width: 30,
                height: 30,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: i < course.absences
                      ? palette[8].withOpacity(.85)
                      : cs.onSurface.withOpacity(.06),
                  borderRadius: BorderRadius.circular(9),
                  border: i + 1 == _warn
                      ? Border.all(color: palette[6], width: 2)
                      : null,
                ),
                child: Text(faNum(i + 1),
                    style: TextStyle(
                        fontSize: 11,
                        color: i < course.absences ? Colors.white : null)),
              ),
          ]),
          const SizedBox(height: 8),
          Text(
              'خانه‌های قرمز غیبت‌اند؛ خانه با قاب نارنجی آستانه هشدار است.',
              style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant)),
          const Divider(height: 20),
          InkWell(
            onTap: _editWarn,
            child: Row(children: [
              const Icon(Icons.notifications_active_outlined, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                    'آستانه هشدار: ${faNum(_warn)} جلسه'
                    '${ownWarn == null ? ' (تنظیم کلی آکادمی)' : ' (مخصوص این درس)'}',
                    style: const TextStyle(fontSize: 13)),
              ),
              const Icon(Icons.edit_outlined, size: 16),
            ]),
          ),
        ]),
      ),
      if (warn) ...[const SizedBox(height: 10), _warnBox(over)],
      const SizedBox(height: 10),
      _weeklyAttendance(),
      const GlassHeader('دفتر حضور و غیاب'),
      AttendanceSection(course: course, onChanged: _load),
    ];
  }

  Future<void> _editWarn() async {
    final c = TextEditingController(text: '${ownWarn ?? _warn}');
    final r = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('آستانه هشدار غیبت'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('سقف مجاز این درس ${faNum(course.maxAbsences)} جلسه است. '
              'از چند غیبت هشدار بدهم؟'),
          TextField(
              controller: c,
              autofocus: true,
              keyboardType: TextInputType.number),
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, ''),
              child: const Text('تنظیم کلی')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, c.text),
              child: const Text('ثبت')),
        ],
      ),
    );
    c.dispose();
    if (r == null) return;
    final v = int.tryParse(r.trim());
    await AppDb.instance
        .setAbsWarn(course.id!, r.trim().isEmpty || v == null || v < 1 ? null : v);
    _load();
  }

  /// درصد حضور هر هفته (۸ هفته اخیر) از دفتر حضور و غیاب
  Widget _weeklyAttendance() {
    final cs = Theme.of(context).colorScheme;
    final now = DateTime.now();
    // شروع هفته (شنبه) جاری
    final w0 = DateTime(now.year, now.month, now.day)
        .subtract(Duration(days: faWeekdayIndex(now)));
    final present = List.filled(8, 0), all = List.filled(8, 0);
    for (final a in attendance) {
      final d = DateTime(a.date.year, a.date.month, a.date.day);
      // چند هفته قبل از هفته جاری؟ (۰ = همین هفته)
      final ago =
          d.isBefore(w0) ? ((w0.difference(d).inDays - 1) ~/ 7) + 1 : 0;
      final idx = 7 - ago;
      if (idx < 0 || idx > 7) continue;
      all[idx]++;
      if (a.status != 1) present[idx]++;
    }
    final any = all.any((x) => x > 0);
    return Glass(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('حضور به تفکیک هفته',
            style: TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        if (!any)
          Text('با ثبت جلسه‌ها در دفتر حضور، نمودار هفتگی ساخته می‌شود.',
              style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant))
        else
          SizedBox(
            height: 60,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: List.generate(8, (i) {
                final p = all[i] == 0 ? 0.0 : present[i] / all[i];
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: Container(
                      height: all[i] == 0 ? 3 : 6 + 50 * p,
                      decoration: BoxDecoration(
                          color: all[i] == 0
                              ? cs.onSurface.withOpacity(.08)
                              : p < .75
                                  ? palette[8]
                                  : cs.primary.withOpacity(i == 7 ? 1 : .55),
                          borderRadius: BorderRadius.circular(5)),
                    ),
                  ),
                );
              }),
            ),
          ),
      ]),
    );
  }
}
