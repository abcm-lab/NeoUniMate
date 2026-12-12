import 'package:flutter/material.dart';

import '../db/app_db.dart';
import '../models/models.dart';
import '../utils/fa.dart';
import '../widgets/glass.dart';
import '../widgets/jalali_picker.dart';
import 'terms_screen.dart' show confirmDelete;

/// رنگ هر نوع نمره
Color gradeKindColor(String kind) {
  final i = GradeEntry.kinds.indexOf(kind);
  return palette[(i < 0 ? 7 : i) % palette.length];
}

/// بخش «نمره‌ها» در صفحه درس:
/// چند نمره با نوع و تاریخ، میانگین وزنی، نمره هدف و نمره نهایی
class GradesSection extends StatefulWidget {
  final Course course;
  final VoidCallback? onChanged;
  const GradesSection({super.key, required this.course, this.onChanged});

  @override
  State<GradesSection> createState() => _GradesSectionState();
}

class _GradesSectionState extends State<GradesSection> {
  List<GradeEntry> grades = [];
  double? target;
  late Course course = widget.course;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final db = AppDb.instance;
    final g = await db.gradesOf(course.id!);
    final t = await db.courseTarget(course.id!);
    final c = await db.courseById(course.id!);
    if (mounted) {
      setState(() {
        grades = g;
        target = t;
        if (c != null) course = c;
      });
    }
  }

  Future<void> _edit([GradeEntry? old]) async {
    final r = await showModalBottomSheet<GradeEntry>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _GradeSheet(courseId: course.id!, old: old),
    );
    if (r == null) return;
    await AppDb.instance.saveGrade(r);
    _load();
    widget.onChanged?.call();
  }

  Future<void> _setTarget() async {
    final ctrl = TextEditingController(text: target?.toString() ?? '');
    final r = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('نمره هدف این درس (از ۲۰)'),
        content: TextField(
            controller: ctrl,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, ''),
              child: const Text('حذف هدف')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, ctrl.text),
              child: const Text('ثبت')),
        ],
      ),
    );
    if (r == null) return;
    final v = double.tryParse(r.trim());
    await AppDb.instance
        .setCourseTarget(course.id!, (v != null && v >= 0 && v <= 20) ? v : null);
    _load();
  }

  /// نمره نهایی (کارنامه) — جدا از نمره‌های طول ترم
  Future<void> _setFinal(double? avg) async {
    final ctrl = TextEditingController(text: course.grade?.toString() ?? '');
    final r = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('نمره نهایی کارنامه'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
              controller: ctrl,
              autofocus: true,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true)),
          if (avg != null)
            TextButton(
                onPressed: () =>
                    ctrl.text = avg.toStringAsFixed(2),
                child: Text('استفاده از میانگین (${faDouble(avg)})')),
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, ''),
              child: const Text('پاک کردن')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, ctrl.text),
              child: const Text('ثبت')),
        ],
      ),
    );
    if (r == null) return;
    final g = double.tryParse(r.trim());
    if (r.trim().isEmpty) {
      await AppDb.instance.saveCourse(course.copyWith(clearGrade: true));
    } else if (g != null && g >= 0 && g <= 20) {
      await AppDb.instance.saveCourse(course.copyWith(grade: g));
    }
    _load();
    widget.onChanged?.call();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final avg = gradeAverage(grades);
    final c = Color(course.color);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
      children: [
        Text('هر نمره‌ای که در طول ترم می‌گیری (کوییز، کلاسی، میان‌ترم...) '
            'را با نوع و تاریخش ثبت کن. میانگین وزنی خودکار حساب می‌شود.',
            style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant)),
        const SizedBox(height: 14),
        Glass(
          tint: c,
          child: Row(children: [
            Ring(
              value: (avg ?? 0) / 20,
              color: c,
              size: 76,
              center: Text(avg == null ? '—' : faDouble(avg),
                  style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('میانگین نمره‌ها (از ۲۰)',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  InkWell(
                    onTap: _setTarget,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(children: [
                        const Icon(Icons.flag_outlined, size: 18),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(target == null
                              ? 'نمره هدف: تعیین نشده (بزن)'
                              : 'هدف: ${faDouble(target!)}'
                                  '${avg == null ? '' : avg >= target! ? ' ✓ رسیدی' : ' • ${faDouble(target! - avg)} کم داری'}'),
                        ),
                      ]),
                    ),
                  ),
                  InkWell(
                    onTap: () => _setFinal(avg),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(children: [
                        const Icon(Icons.verified_outlined, size: 18),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(course.grade == null
                              ? 'نمره نهایی کارنامه: ثبت نشده'
                              : 'نمره نهایی: ${faDouble(course.grade!)}'),
                        ),
                      ]),
                    ),
                  ),
                ],
              ),
            ),
          ]),
        ),
        const SizedBox(height: 8),
        Row(children: [
          const Expanded(
              child: Text('نمره‌های ثبت‌شده',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
          FilledButton.tonalIcon(
              onPressed: () => _edit(),
              icon: const Icon(Icons.add),
              label: const Text('نمره جدید')),
        ]),
        const SizedBox(height: 8),
        if (grades.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: Text('هنوز نمره‌ای ثبت نشده.')),
          ),
        ...grades.map((g) {
          final k = gradeKindColor(g.kind);
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Glass(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              onTap: () => _edit(g),
              child: Row(children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                      color: k.withOpacity(.18),
                      borderRadius: BorderRadius.circular(14)),
                  child: Text(g.kind,
                      style: TextStyle(
                          color: k, fontWeight: FontWeight.w700, fontSize: 12)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(g.title.isEmpty ? g.kind : g.title,
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                      Text(
                          '${jalaliShort(g.date)}'
                          '${g.weight != 1 ? ' • ضریب ${faNum(g.weight.toStringAsFixed(g.weight % 1 == 0 ? 0 : 1))}' : ''}',
                          style: TextStyle(
                              fontSize: 12, color: cs.onSurfaceVariant)),
                    ],
                  ),
                ),
                Text(
                    '${faNum(_fmt(g.score))} از ${faNum(_fmt(g.maxScore))}',
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 15)),
                IconButton(
                  icon: const Icon(Icons.delete_outline, size: 20),
                  onPressed: () async {
                    if (await confirmDelete(context, 'این نمره حذف شود؟')) {
                      await AppDb.instance.deleteGrade(g.id!);
                      _load();
                      widget.onChanged?.call();
                    }
                  },
                ),
              ]),
            ),
          );
        }),
      ],
    );
  }

  static String _fmt(double v) =>
      v % 1 == 0 ? v.toStringAsFixed(0) : v.toStringAsFixed(2);
}

/// برگه ثبت یا ویرایش یک نمره
class _GradeSheet extends StatefulWidget {
  final int courseId;
  final GradeEntry? old;
  const _GradeSheet({required this.courseId, this.old});

  @override
  State<_GradeSheet> createState() => _GradeSheetState();
}

class _GradeSheetState extends State<_GradeSheet> {
  late String kind = widget.old?.kind ?? GradeEntry.kinds.first;
  late final title = TextEditingController(text: widget.old?.title);
  late final score =
      TextEditingController(text: widget.old?.score.toString() ?? '');
  late final max =
      TextEditingController(text: (widget.old?.maxScore ?? 20).toString());
  late final weight =
      TextEditingController(text: (widget.old?.weight ?? 1).toString());
  late DateTime date = widget.old?.date ?? DateTime.now();
  String? error;

  void _save() {
    final s = double.tryParse(score.text.trim());
    final m = double.tryParse(max.text.trim()) ?? 20;
    final w = double.tryParse(weight.text.trim()) ?? 1;
    if (s == null || s < 0 || m <= 0 || s > m || w <= 0) {
      setState(() => error = 'نمره باید عددی بین صفر و حداکثر باشد.');
      return;
    }
    Navigator.pop(
        context,
        GradeEntry(
            id: widget.old?.id,
            courseId: widget.courseId,
            title: title.text.trim(),
            kind: kind,
            score: s,
            maxScore: m,
            weight: w,
            date: date));
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
          16, 16, 16, 16 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.old == null ? 'نمره جدید' : 'ویرایش نمره',
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: GradeEntry.kinds
                  .map((k) => ChoiceChip(
                        label: Text(k),
                        selected: kind == k,
                        onSelected: (_) => setState(() => kind = k),
                      ))
                  .toList(),
            ),
            const SizedBox(height: 14),
            TextField(
                controller: title,
                decoration: const InputDecoration(
                    labelText: 'عنوان (اختیاری)', hintText: 'مثلاً کوییز فصل ۲')),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: TextField(
                    controller: score,
                    autofocus: widget.old == null,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'نمره *')),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                    controller: max,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'از (حداکثر)')),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                    controller: weight,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'ضریب')),
              ),
            ]),
            const SizedBox(height: 8),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.event),
              title: Text(jalaliLong(date)),
              onTap: () async {
                final d = await showJalaliDatePicker(context, initial: date);
                if (d != null) setState(() => date = d);
              },
            ),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(error!,
                    style:
                        TextStyle(color: Theme.of(context).colorScheme.error)),
              ),
            FilledButton(onPressed: _save, child: const Text('ذخیره')),
          ],
        ),
      ),
    );
  }
}
