import 'package:flutter/material.dart';

import '../db/app_db.dart';
import '../models/models.dart';
import '../utils/fa.dart';
import '../widgets/glass.dart';

/// کارهای روزانه (صفحه مستقل)
class TodosScreen extends StatelessWidget {
  const TodosScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('کارهای روزانه')),
      body: const TodosBody());
}

/// بدنه کارها بدون Scaffold: نوار روزهای هفته، تیک، انتقال به فردا
class TodosBody extends StatefulWidget {
  /// بعد از هر تغییر صدا زده می‌شود (مثلاً برای به‌روز کردن حلقه پیشرفت)
  final VoidCallback? onChanged;
  const TodosBody({super.key, this.onChanged});

  @override
  State<TodosBody> createState() => _TodosBodyState();
}

DateTime _d0(DateTime d) => DateTime(d.year, d.month, d.day);

class _TodosBodyState extends State<TodosBody>
    with AutomaticKeepAliveClientMixin {
  DateTime day = _d0(DateTime.now());
  List<Todo> list = [];
  final input = TextEditingController();

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  Future<void> _load({bool changed = false}) async {
    final l = await AppDb.instance.todosFor(day);
    if (mounted) setState(() => list = l);
    if (changed) widget.onChanged?.call();
  }

  void _go(DateTime d) {
    day = _d0(d);
    _load();
  }

  Future<void> _add() async {
    final t = input.text.trim();
    if (t.isEmpty) return;
    input.clear();
    await AppDb.instance
        .saveTodo(Todo(title: t, day: day, created: DateTime.now()));
    _load(changed: true);
  }

  /// همه کارهای انجام‌نشده را به روز بعد ببر
  Future<void> _moveUndone() async {
    final undone = list.where((t) => !t.done).toList();
    if (undone.isEmpty) return;
    final next = day.add(const Duration(days: 1));
    for (final t in undone) {
      await AppDb.instance.saveTodo(t.copyWith(day: next));
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content:
              Text('${faNum(undone.length)} کار به روز بعد منتقل شد ➡️')));
    }
    _load(changed: true);
  }

  Future<void> _rename(Todo t) async {
    final c = TextEditingController(text: t.title);
    final r = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('ویرایش کار'),
        content: TextField(controller: c, autofocus: true),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('انصراف')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, c.text.trim()),
              child: const Text('ثبت')),
        ],
      ),
    );
    c.dispose();
    if (r == null || r.isEmpty) return;
    await AppDb.instance.saveTodo(t.copyWith(title: r));
    _load(changed: true);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final cs = Theme.of(context).colorScheme;
    final today = _d0(DateTime.now());
    // هفته‌ای که روز انتخابی در آن است (شنبه تا جمعه)
    final weekStart = day.subtract(Duration(days: faWeekdayIndex(day)));
    final week = List.generate(7, (i) => weekStart.add(Duration(days: i)));
    final done = list.where((t) => t.done).length;
    final undone = list.length - done;
    return Column(children: [
      // نوار روزهای هفته
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: Glass(
          padding: const EdgeInsets.fromLTRB(6, 10, 6, 10),
          child: Column(children: [
            Row(children: [
              IconButton(
                  tooltip: 'هفته قبل',
                  icon: const Icon(Icons.chevron_right),
                  onPressed: () => _go(day.subtract(const Duration(days: 7)))),
              Expanded(
                child: Text(
                    day == today ? 'امروز • ${jalaliLong(day)}' : jalaliLong(day),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w700)),
              ),
              if (day != today)
                TextButton(
                    onPressed: () => _go(today), child: const Text('امروز')),
              IconButton(
                  tooltip: 'هفته بعد',
                  icon: const Icon(Icons.chevron_left),
                  onPressed: () => _go(day.add(const Duration(days: 7)))),
            ]),
            const SizedBox(height: 6),
            Row(
              children: week.map((d) {
                final sel = d == day;
                final isToday = d == today;
                return Expanded(
                  child: GestureDetector(
                    onTap: () => _go(d),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: const EdgeInsets.symmetric(horizontal: 2),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color: sel ? cs.primary : Colors.transparent,
                        borderRadius: BorderRadius.circular(14),
                        border: isToday && !sel
                            ? Border.all(color: cs.primary, width: 1.5)
                            : null,
                      ),
                      child: Column(children: [
                        Text(weekDays[faWeekdayIndex(d)].substring(0, 1),
                            style: TextStyle(
                                fontSize: 12,
                                color: sel ? cs.onPrimary : cs.onSurfaceVariant)),
                        const SizedBox(height: 2),
                        Text(jalaliShort(d).split('/').last,
                            style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: sel ? cs.onPrimary : null)),
                      ]),
                    ),
                  ),
                );
              }).toList(),
            ),
          ]),
        ),
      ),
      if (list.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 12, 0),
          child: Row(children: [
            Expanded(
              child: Text(
                  '${faNum(done)} از ${faNum(list.length)} کار انجام شد',
                  style: TextStyle(color: cs.onSurfaceVariant)),
            ),
            if (undone > 0)
              TextButton.icon(
                onPressed: _moveUndone,
                icon: const Icon(Icons.redo, size: 18),
                label: const Text('انجام‌نشده‌ها به فردا'),
              ),
          ]),
        ),
      Expanded(
        child: list.isEmpty
            ? Center(
                child: Text('برای این روز کاری ننوشتی ✨',
                    style: TextStyle(color: cs.onSurfaceVariant)))
            : ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                itemCount: list.length,
                itemBuilder: (_, i) => _item(list[i], cs),
              ),
      ),
      // ورودی سریع پایین صفحه
      SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Row(children: [
            Expanded(
              child: TextField(
                controller: input,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _add(),
                style: const TextStyle(fontSize: 16),
                decoration: InputDecoration(
                    hintText: day == today
                        ? 'کار جدید برای امروز...'
                        : 'کار جدید برای ${jalaliShort(day)}...'),
              ),
            ),
            const SizedBox(width: 8),
            CircleBtn(Icons.add, filled: true, onTap: _add),
          ]),
        ),
      ),
    ]);
  }

  Widget _item(Todo t, ColorScheme cs) {
    final late = t.day.isBefore(day) && !t.done;
    return Dismissible(
      key: ValueKey(t.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: AlignmentDirectional.centerEnd,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: const Icon(Icons.delete_outline, color: Colors.red),
      ),
      onDismissed: (_) async {
        await AppDb.instance.deleteTodo(t.id!);
        _load(changed: true);
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Glass(
          padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
          radius: 20,
          onTap: () async {
            await AppDb.instance.saveTodo(t.copyWith(done: !t.done));
            _load(changed: true);
          },
          child: Row(children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: t.done ? cs.primary : Colors.transparent,
                border: Border.all(
                    color: t.done ? cs.primary : cs.outline, width: 2),
              ),
              child: t.done
                  ? const Icon(Icons.check, size: 16, color: Colors.white)
                  : null,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: StrikeText(t.title, done: t.done),
              ),
            ),
            if (late)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                    color: Colors.orange.withOpacity(.15),
                    borderRadius: BorderRadius.circular(10)),
                child: const Text('عقب‌افتاده',
                    style: TextStyle(fontSize: 11, color: Colors.orange)),
              ),
            PopupMenuButton<int>(
              icon: const Icon(Icons.more_vert, size: 20),
              onSelected: (v) async {
                if (v == 1) {
                  await AppDb.instance.saveTodo(
                      t.copyWith(day: day.add(const Duration(days: 1))));
                  _load(changed: true);
                } else if (v == 2) {
                  _rename(t);
                } else {
                  await AppDb.instance.deleteTodo(t.id!);
                  _load(changed: true);
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 1, child: Text('انتقال به فردا')),
                PopupMenuItem(value: 2, child: Text('ویرایش')),
                PopupMenuItem(value: 3, child: Text('حذف')),
              ],
            ),
          ]),
        ),
      ),
    );
  }
}

/// متن با خط‌خوردگی متحرک (از راست به چپ کشیده می‌شود)
class StrikeText extends StatelessWidget {
  final String text;
  final bool done;
  const StrikeText(this.text, {super.key, required this.done});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return TweenAnimationBuilder<double>(
      tween: Tween(end: done ? 1 : 0),
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
      builder: (_, v, child) => CustomPaint(
        foregroundPainter: _StrikePainter(
            v, cs.onSurfaceVariant, Directionality.of(context)),
        child: child,
      ),
      child: AnimatedDefaultTextStyle(
        duration: const Duration(milliseconds: 300),
        style: TextStyle(
            fontSize: 16.5,
            fontFamily: DefaultTextStyle.of(context).style.fontFamily,
            color: done ? cs.onSurfaceVariant : cs.onSurface),
        child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
    );
  }
}

class _StrikePainter extends CustomPainter {
  final double v;
  final Color c;
  final TextDirection dir;
  _StrikePainter(this.v, this.c, this.dir);

  @override
  void paint(Canvas canvas, Size s) {
    if (v <= 0) return;
    final y = s.height / 2 + 1;
    final p = Paint()
      ..color = c
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    final w = s.width * v;
    if (dir == TextDirection.rtl) {
      canvas.drawLine(Offset(s.width, y), Offset(s.width - w, y), p);
    } else {
      canvas.drawLine(Offset(0, y), Offset(w, y), p);
    }
  }

  @override
  bool shouldRepaint(_StrikePainter o) => o.v != v || o.c != c;
}
