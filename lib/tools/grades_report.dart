import 'package:flutter/material.dart';

import '../db/app_db.dart';
import '../models/models.dart';
import '../utils/fa.dart';
import '../widgets/glass.dart';

/// گزارش نمرات: نمودار نمره هر درس و مقایسه معدل ترم‌ها
class GradesReportScreen extends StatefulWidget {
  /// true = از تب ابزارهای آکادمی: «پیش‌بینی ترم جاری» بالای گزارش
  final bool forecast;
  const GradesReportScreen({super.key, this.forecast = false});

  @override
  State<GradesReportScreen> createState() => _GradesReportScreenState();
}

class _GradesReportScreenState extends State<GradesReportScreen> {
  List<(Term, List<Course>, double?)> terms = [];
  int sel = 0;
  bool loading = true;
  // پیش‌بینی ترم جاری: درس → (نمره پیش‌بینی، تعداد نمره ثبت‌شده)
  Map<Course, (double?, int)> pred = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final db = AppDb.instance;
    final ts = await db.terms();
    final out = <(Term, List<Course>, double?)>[];
    for (final t in ts) {
      final cs = await db.courses(t.id!);
      out.add((
        t,
        cs,
        weightedAverage(cs.map((c) => (grade: c.grade, units: c.units)))
      ));
    }
    final ai = out.indexWhere((e) => e.$1.isActive);
    final p = <Course, (double?, int)>{};
    if (ai >= 0) {
      final g = await db.gradesOfTerm(out[ai].$1.id!);
      for (final c in out[ai].$2) {
        final mine = g.where((e) => e.courseId == c.id).toList();
        p[c] = (c.grade ?? gradeAverage(mine), mine.length);
      }
    }
    if (mounted) {
      setState(() {
        pred = p;
        terms = out;
        sel = ai < 0 ? 0 : ai;
        loading = false;
      });
    }
  }

  Color _gradeColor(double g) => g >= 17
      ? palette[2]
      : g >= 14
          ? palette[1]
          : g >= 12
              ? palette[6]
              : palette[8];

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    if (loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (terms.isEmpty) {
      return Scaffold(
          appBar: AppBar(title: const Text('گزارش نمرات')),
          body: const Center(child: Text('هنوز ترمی نساختی.')));
    }
    final t = terms[sel];
    final graded = t.$2.where((c) => c.grade != null).toList();
    final units = t.$2.fold<int>(0, (a, c) => a + c.units);
    final passed =
        graded.where((c) => c.grade! >= 10).fold<int>(0, (a, c) => a + c.units);
    final allAvg = weightedAverage(
        terms.expand((e) => e.$2).map((c) => (grade: c.grade, units: c.units)));
    return Scaffold(
      appBar: AppBar(
          title: Text(widget.forecast ? 'پیش‌بینی ترم' : 'گزارش نمرات')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          if (widget.forecast) ..._forecast(cs),
          if (terms.length > 1)
            SizedBox(
              height: 42,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: List.generate(
                    terms.length,
                    (i) => Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: ChoiceChip(
                            label: Text(terms[i].$1.name),
                            selected: i == sel,
                            onSelected: (_) => setState(() => sel = i),
                          ),
                        )),
              ),
            ),
          const SizedBox(height: 8),
          Glass(
            child: Row(children: [
              Ring(
                value: (t.$3 ?? 0) / 20,
                color: cs.primary,
                size: 92,
                center: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(t.$3 == null ? '—' : faDouble(t.$3!),
                      style: const TextStyle(
                          fontSize: 20, fontWeight: FontWeight.w700)),
                  const Text('معدل', style: TextStyle(fontSize: 11)),
                ]),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _stat('واحد ترم', faNum(units)),
                      _stat('واحد پاس‌شده', faNum(passed)),
                      _stat('درس نمره‌دار',
                          '${faNum(graded.length)} از ${faNum(t.$2.length)}'),
                      if (allAvg != null) _stat('معدل کل', faDouble(allAvg)),
                    ]),
              ),
            ]),
          ),
          const GlassHeader('نمره درس‌ها'),
          if (graded.isEmpty)
            const Glass(
                child:
                    Text('هنوز نمره‌ای ثبت نشده. از صفحه درس نمره را وارد کن.'))
          else
            Glass(
              child: Column(
                children: (graded..sort((a, b) => b.grade!.compareTo(a.grade!)))
                    .map((c) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 7),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(children: [
                                Expanded(
                                    child: Text(c.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w600))),
                                Text('${faNum(c.units)} واحد  ',
                                    style: TextStyle(
                                        fontSize: 11,
                                        color: cs.onSurfaceVariant)),
                                Text(faDouble(c.grade!),
                                    style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: _gradeColor(c.grade!))),
                              ]),
                              const SizedBox(height: 6),
                              TweenAnimationBuilder<double>(
                                tween: Tween(begin: 0, end: c.grade! / 20),
                                duration: const Duration(milliseconds: 800),
                                curve: Curves.easeOutCubic,
                                builder: (_, v, __) => ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: LinearProgressIndicator(
                                    value: v,
                                    minHeight: 10,
                                    color: _gradeColor(c.grade!),
                                    backgroundColor:
                                        _gradeColor(c.grade!).withOpacity(.12),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ))
                    .toList(),
              ),
            ),
          if (terms.where((e) => e.$3 != null).length > 1) ...[
            const GlassHeader('روند معدل ترم‌ها'),
            Glass(
              child: SizedBox(
                height: 160,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: terms
                      .where((e) => e.$3 != null)
                      .map((e) => Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                Text(faDouble(e.$3!),
                                    style: const TextStyle(fontSize: 11)),
                                const SizedBox(height: 4),
                                TweenAnimationBuilder<double>(
                                  tween: Tween(begin: 0, end: e.$3! / 20),
                                  duration: const Duration(milliseconds: 800),
                                  builder: (_, v, __) => Container(
                                    width: 26,
                                    height: 110 * v,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(10),
                                      gradient: LinearGradient(
                                          begin: Alignment.topCenter,
                                          end: Alignment.bottomCenter,
                                          colors: [
                                            cs.primary.withOpacity(.6),
                                            cs.primary
                                          ]),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(e.$1.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 11)),
                              ],
                            ),
                          ))
                      .toList(),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// پیش‌بینی معدل ترم جاری از نمره‌های طول ترم (نمره نهایی اگر ثبت شده)
  List<Widget> _forecast(ColorScheme cs) {
    if (pred.isEmpty) {
      return const [
        Glass(child: Text('ترم جاری درسی ندارد؛ پیش‌بینی ممکن نیست.')),
        SizedBox(height: 8),
      ];
    }
    final gpa = weightedAverage(
        pred.entries.map((e) => (grade: e.value.$1, units: e.key.units)));
    final known = pred.values.where((v) => v.$1 != null).length;
    return [
      Glass(
        tint: cs.primary,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Expanded(
                child: Text('معدل پیش‌بینی‌شده ترم جاری',
                    style: TextStyle(fontWeight: FontWeight.w700))),
            Text(gpa == null ? '—' : faDouble(gpa),
                style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: gpa == null ? null : _gradeColor(gpa))),
          ]),
          Text(
              'بر اساس ${faNum(known)} درس از ${faNum(pred.length)} — میانگین وزنی نمره‌های طول ترم؛ نمره نهایی اگر ثبت شده باشد.',
              style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
          const SizedBox(height: 10),
          for (final e in pred.entries)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(children: [
                Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                        color: Color(e.key.color), shape: BoxShape.circle)),
                const SizedBox(width: 8),
                Expanded(
                    child: Text(e.key.name,
                        maxLines: 1, overflow: TextOverflow.ellipsis)),
                Text(
                    e.key.grade != null
                        ? 'نهایی  '
                        : '${faNum(e.value.$2)} نمره  ',
                    style:
                        TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
                Text(e.value.$1 == null ? '—' : faDouble(e.value.$1!),
                    style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: e.value.$1 == null
                            ? null
                            : _gradeColor(e.value.$1!))),
              ]),
            ),
        ]),
      ),
      const SizedBox(height: 8),
    ];
  }

  Widget _stat(String a, String b) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(children: [
          Expanded(child: Text(a, style: const TextStyle(fontSize: 13))),
          Text(b, style: const TextStyle(fontWeight: FontWeight.w700)),
        ]),
      );
}
