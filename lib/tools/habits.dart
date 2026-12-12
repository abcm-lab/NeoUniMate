import 'package:flutter/material.dart';

import 'package:shamsi_date/shamsi_date.dart';

import '../db/app_db.dart';
import '../models/models.dart';
import '../screens/terms_screen.dart' show confirmDelete;
import '../utils/fa.dart';
import '../widgets/glass.dart';

/// عادت‌سنج: هر روز تیک بزن، رشته روزهای پیاپی را نگه دار
class HabitsScreen extends StatelessWidget {
  const HabitsScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('عادت‌سنج')),
      body: const HabitsBody());
}

/// بدنه عادت‌ها بدون Scaffold: تیک ۷ روز، رشته روزها، نقشه ماه
class HabitsBody extends StatefulWidget {
  /// بعد از هر تغییر صدا زده می‌شود
  final VoidCallback? onChanged;
  const HabitsBody({super.key, this.onChanged});

  @override
  State<HabitsBody> createState() => _HabitsBodyState();
}

class _HabitsBodyState extends State<HabitsBody>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  List<Habit> habits = [];
  Map<int, Set<String>> logs = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool changed = false}) async {
    final h = await AppDb.instance.habits();
    final l = await AppDb.instance.habitLogs();
    if (mounted) {
      setState(() {
        habits = h;
        logs = l;
      });
    }
    if (changed) widget.onChanged?.call();
  }

  DateTime get _today {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  /// روزهای پیاپی تا امروز (اگر امروز هنوز تیک نخورده، از دیروز حساب می‌شود)
  int _streak(Set<String> done) {
    var d = _today;
    if (!done.contains(dayKey(d))) d = d.subtract(const Duration(days: 1));
    var s = 0;
    while (done.contains(dayKey(d))) {
      s++;
      d = d.subtract(const Duration(days: 1));
    }
    return s;
  }

  Future<void> _edit([Habit? h]) async {
    final ctl = TextEditingController(text: h?.name);
    var color = h?.color ?? habits.length % palette.length;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(h == null ? 'عادت جدید' : 'ویرایش عادت'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
                controller: ctl,
                autofocus: true,
                decoration:
                    const InputDecoration(hintText: 'مثلاً ۳۰ دقیقه مطالعه')),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: List.generate(
                palette.length,
                (i) => GestureDetector(
                  onTap: () => setD(() => color = i),
                  child: CircleAvatar(
                    radius: 15,
                    backgroundColor: palette[i],
                    child: color == i
                        ? const Icon(Icons.check, size: 16, color: Colors.white)
                        : null,
                  ),
                ),
              ),
            ),
          ]),
          actions: [
            if (h != null)
              TextButton(
                  onPressed: () async {
                    Navigator.pop(ctx, false);
                    if (await confirmDelete(
                        context, 'عادت «${h.name}» حذف شود؟')) {
                      await AppDb.instance.deleteHabit(h.id!);
                      _load(changed: true);
                    }
                  },
                  child: const Text('حذف')),
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('انصراف')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('ثبت')),
          ],
        ),
      ),
    );
    if (ok != true || ctl.text.trim().isEmpty) return;
    await AppDb.instance.saveHabit(Habit(
        id: h?.id,
        name: ctl.text.trim(),
        color: color,
        created: h?.created ?? DateTime.now()));
    _load(changed: true);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    const names = ['ش', 'ی', 'د', 'س', 'چ', 'پ', 'ج'];
    final week =
        List.generate(7, (i) => _today.subtract(Duration(days: 6 - i)));
    final doneToday = habits
        .where((h) => logs[h.id]?.contains(dayKey(_today)) == true)
        .length;
    return ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          Row(children: [
            Expanded(
              child: Text(
                  habits.isEmpty
                      ? 'هنوز عادتی نساختی'
                      : 'امروز ${faNum(doneToday)} از ${faNum(habits.length)} عادت',
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w700)),
            ),
            FilledButton.tonalIcon(
                onPressed: _edit,
                icon: const Icon(Icons.add),
                label: const Text('عادت جدید')),
          ]),
          const SizedBox(height: 10),
          if (habits.isNotEmpty) _MonthHeat(habits: habits, logs: logs),
          if (habits.isEmpty)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Text('یک عادت خوب بساز؛ مثلاً «مرور درس» یا «ورزش» 🌱',
                  textAlign: TextAlign.center),
            ),
          for (final h in habits)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Glass(
                tint: palette[h.color % palette.length],
                onTap: () => _edit(h),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Expanded(
                            child: Text(h.name,
                                style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700))),
                        const Icon(Icons.local_fire_department, size: 18),
                        Text(' ${faNum(_streak(logs[h.id] ?? {}))} روز'),
                      ]),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: week.map((d) {
                          final k = dayKey(d);
                          final done = logs[h.id]?.contains(k) == true;
                          final c = palette[h.color % palette.length];
                          return Column(children: [
                            Text(names[faWeekdayIndex(d)],
                                style: const TextStyle(fontSize: 11)),
                            const SizedBox(height: 4),
                            InkWell(
                              customBorder: const CircleBorder(),
                              onTap: () async {
                                await AppDb.instance
                                    .toggleHabit(h.id!, k, !done);
                                _load(changed: true);
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: done ? c : c.withOpacity(.12),
                                  border: d == _today
                                      ? Border.all(color: c, width: 2)
                                      : null,
                                ),
                                child: done
                                    ? const Icon(Icons.check,
                                        color: Colors.white, size: 20)
                                    : Center(
                                        child: Text(faNum(d.day),
                                            style:
                                                const TextStyle(fontSize: 11))),
                              ),
                            ),
                          ]);
                        }).toList(),
                      ),
                    ]),
              ),
            ),
        ],
      );
  }
}

/// نقشه حرارتی ماه شمسی جاری: هر خانه یک روز، پررنگی = درصد عادت‌های انجام‌شده
class _MonthHeat extends StatelessWidget {
  final List<Habit> habits;
  final Map<int, Set<String>> logs;
  const _MonthHeat({required this.habits, required this.logs});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final now = Jalali.now();
    final first = Jalali(now.year, now.month, 1);
    final len = first.monthLength;
    final offset = first.weekDay - 1; // شنبه = ۱ در shamsi_date
    final today = DateTime.now();
    final todayKey = dayKey(today);
    const names = ['ش', 'ی', 'د', 'س', 'چ', 'پ', 'ج'];
    final cells = <Widget>[
      for (final n in names)
        Center(
            child: Text(n,
                style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant))),
      for (var i = 0; i < offset; i++) const SizedBox(),
    ];
    var activeDays = 0;
    for (var d = 1; d <= len; d++) {
      final g = Jalali(now.year, now.month, d).toDateTime();
      final k = dayKey(g);
      final cnt = habits.where((h) => logs[h.id]?.contains(k) == true).length;
      final ratio = cnt / habits.length;
      if (cnt > 0) activeDays++;
      final future = d > now.day;
      cells.add(Tooltip(
        message: '${faNum(d)} ${first.formatter.mN}: ${faNum(cnt)} از ${faNum(habits.length)}',
        child: Container(
          margin: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            color: future
                ? cs.onSurface.withOpacity(.04)
                : Color.lerp(cs.primary.withOpacity(.08), cs.primary, ratio),
            borderRadius: BorderRadius.circular(7),
            border: k == todayKey
                ? Border.all(color: cs.onSurface.withOpacity(.6), width: 1.5)
                : null,
          ),
          child: Center(
            child: Text(faNum(d),
                style: TextStyle(
                    fontSize: 10,
                    color: ratio > .5 && !future ? Colors.white : null)),
          ),
        ),
      ));
    }
    return Glass(
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text('${first.formatter.mN} ${faNum(now.year)}',
                style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
          Text('${faNum(activeDays)} روز فعال',
              style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
        ]),
        const SizedBox(height: 8),
        GridView.count(
          crossAxisCount: 7,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: 1.25,
          children: cells,
        ),
      ]),
    );
  }
}
