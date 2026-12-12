import 'package:flutter/material.dart';

import '../db/app_db.dart';
import '../utils/fa.dart';

/// معدل هدف: با معدل فعلی و واحدهای باقی‌مانده، چه میانگینی لازم است؟
class GradeGoalScreen extends StatefulWidget {
  const GradeGoalScreen({super.key});

  @override
  State<GradeGoalScreen> createState() => _GradeGoalScreenState();
}

class _GradeGoalScreenState extends State<GradeGoalScreen> {
  final avg = TextEditingController();
  final passed = TextEditingController();
  final target = TextEditingController(text: '17');
  final remain = TextEditingController(text: '20');

  @override
  void initState() {
    super.initState();
    // معدل کل از همه ترم‌ها (درس‌هایی که نمره دارند)
    AppDb.instance.allCourses().then((cs) {
      final graded = cs.where((c) => c.grade != null && c.units > 0);
      final u = graded.fold<int>(0, (s, c) => s + c.units);
      if (u == 0 || !mounted) return;
      final w = graded.fold<double>(0, (s, c) => s + c.grade! * c.units);
      setState(() {
        avg.text = (w / u).toStringAsFixed(2);
        passed.text = '$u';
      });
    });
  }

  double? _d(TextEditingController c) {
    const fa = '۰۱۲۳۴۵۶۷۸۹';
    final s = c.text
        .split('')
        .map((ch) => fa.contains(ch) ? '${fa.indexOf(ch)}' : ch)
        .join()
        .replaceAll('٫', '.');
    return double.tryParse(s);
  }

  @override
  Widget build(BuildContext context) {
    final a = _d(avg) ?? 0, p = _d(passed) ?? 0, t = _d(target), r = _d(remain);
    double? need;
    if (t != null && r != null && r > 0) need = (t * (p + r) - a * p) / r;
    final cs = Theme.of(context).colorScheme;
    final ok = need != null && need <= 20;
    return Scaffold(
      appBar: AppBar(title: const Text('معدل هدف')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(children: [
                Row(children: [
                  _f(avg, 'معدل فعلی'),
                  const SizedBox(width: 10),
                  _f(passed, 'واحد گذرانده'),
                ]),
                const SizedBox(height: 12),
                Row(children: [
                  _f(target, 'معدل هدف'),
                  const SizedBox(width: 10),
                  _f(remain, 'واحد باقی‌مانده'),
                ]),
              ]),
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: need == null
                  ? cs.surfaceContainerHighest
                  : ok
                      ? cs.primaryContainer
                      : cs.errorContainer,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(children: [
              const Text('میانگین لازم در واحدهای باقی‌مانده'),
              const SizedBox(height: 8),
              Text(need == null ? '—' : faDouble(need < 0 ? 0 : need),
                  style: const TextStyle(
                      fontSize: 44, fontWeight: FontWeight.w700)),
              if (need != null)
                Text(ok
                    ? (need < 12 ? 'راحت می‌رسی 😎' : 'شدنیه، تلاش کن 💪')
                    : 'با این واحدها به این هدف نمی‌رسی؛ هدف را کمی پایین‌تر بگذار.'),
            ]),
          ),
          const SizedBox(height: 12),
          Text(
              'معدل فعلی از نمره‌های ثبت‌شده در همه ترم‌ها پر شده؛ می‌توانی تغییرش بدهی.',
              style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
        ],
      ),
    );
  }

  Widget _f(TextEditingController c, String label) => Expanded(
        child: TextField(
          controller: c,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(labelText: label),
        ),
      );
}


/// محاسبه معدل وزنی: هر بخش نمره (از ۲۰) و درصد/ضریب خودش را دارد
class WeightedGpaScreen extends StatefulWidget {
  const WeightedGpaScreen({super.key});

  @override
  State<WeightedGpaScreen> createState() => _WeightedGpaScreenState();
}

class _WeightedGpaScreenState extends State<WeightedGpaScreen> {
  // هر ردیف: نام بخش، نمره، وزن
  final rows = <(TextEditingController, TextEditingController,
      TextEditingController)>[];

  @override
  void initState() {
    super.initState();
    for (final r in const [('میان‌ترم', '30'), ('تکلیف و کوییز', '20'), ('پایان‌ترم', '50')]) {
      _add(r.$1, r.$2);
    }
  }

  void _add([String name = '', String w = '']) => rows.add((
        TextEditingController(text: name),
        TextEditingController(),
        TextEditingController(text: w)
      ));

  @override
  void dispose() {
    for (final r in rows) {
      r.$1.dispose();
      r.$2.dispose();
      r.$3.dispose();
    }
    super.dispose();
  }

  /// عدد از متن (ارقام فارسی و ممیز فارسی هم قبول است)
  double? _n(String t) {
    const fa = '۰۱۲۳۴۵۶۷۸۹';
    final s = t
        .split('')
        .map((ch) => fa.contains(ch) ? '${fa.indexOf(ch)}' : ch)
        .join()
        .replaceAll('٫', '.');
    return double.tryParse(s.trim());
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    var sw = 0.0, sum = 0.0, wAll = 0.0;
    for (final r in rows) {
      final w = _n(r.$3.text) ?? 0;
      wAll += w;
      final g = _n(r.$2.text);
      if (g == null || w <= 0) continue;
      sw += g * w;
      sum += w;
    }
    final res = sum == 0 ? null : sw / sum;
    return Scaffold(
      appBar: AppBar(title: const Text('محاسبه معدل وزنی')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('هر بخش: نمره از ۲۰ و وزن (درصد یا ضریب). بخش بدون نمره حساب نمی‌شود.',
              style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant)),
          const SizedBox(height: 12),
          for (final (i, r) in rows.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(children: [
                Expanded(
                    flex: 3,
                    child: TextField(
                        controller: r.$1,
                        decoration: InputDecoration(
                            isDense: true, labelText: 'بخش ${faNum(i + 1)}'))),
                const SizedBox(width: 6),
                Expanded(
                    flex: 2,
                    child: TextField(
                        controller: r.$2,
                        onChanged: (_) => setState(() {}),
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        decoration: const InputDecoration(
                            isDense: true, labelText: 'نمره'))),
                const SizedBox(width: 6),
                Expanded(
                    flex: 2,
                    child: TextField(
                        controller: r.$3,
                        onChanged: (_) => setState(() {}),
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        decoration: const InputDecoration(
                            isDense: true, labelText: 'وزن'))),
                IconButton(
                    tooltip: 'حذف',
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: rows.length <= 1
                        ? null
                        : () => setState(() {
                              final x = rows.removeAt(i);
                              x.$1.dispose();
                              x.$2.dispose();
                              x.$3.dispose();
                            })),
              ]),
            ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
                onPressed: () => setState(_add),
                icon: const Icon(Icons.add),
                label: const Text('بخش جدید')),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
                color: cs.primaryContainer,
                borderRadius: BorderRadius.circular(22)),
            child: Column(children: [
              const Text('معدل وزنی'),
              Text(res == null ? '—' : faDouble(res),
                  style: const TextStyle(
                      fontSize: 40, fontWeight: FontWeight.w700)),
              Text(
                  'جمع وزن‌ها: ${faNum(wAll.toStringAsFixed(wAll % 1 == 0 ? 0 : 1))}'
                  '${wAll == 100 ? ' ✓' : ''}',
                  style: const TextStyle(fontSize: 12)),
            ]),
          ),
        ],
      ),
    );
  }
}
