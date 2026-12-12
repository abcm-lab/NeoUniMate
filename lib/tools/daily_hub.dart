import 'package:flutter/material.dart';

import '../db/app_db.dart';
import '../models/models.dart';
import '../utils/fa.dart';
import '../widgets/glass.dart';
import 'habits.dart';
import 'time_hub.dart' show ToolInfo;
import 'todos.dart';

/// کارهای روزانه و عادت‌ها در یک صفحه، با حلقه پیشرفت امروز
class DailyHubScreen extends StatefulWidget {
  /// زبانه شروع: ۰ کارها، ۱ عادت‌ها
  final int initialTab;
  const DailyHubScreen({super.key, this.initialTab = 0});

  @override
  State<DailyHubScreen> createState() => _DailyHubScreenState();
}

class _DailyHubScreenState extends State<DailyHubScreen> {
  int todoDone = 0, todoAll = 0, habitDone = 0, habitAll = 0;

  @override
  void initState() {
    super.initState();
    _stats();
  }

  /// آمار امروز: کارهای امروز (با عقب‌افتاده‌ها) + عادت‌های تیک‌خورده امروز
  Future<void> _stats() async {
    final db = AppDb.instance;
    final now = DateTime.now();
    final todos = await db.todosFor(now);
    final hs = await db.habits();
    final logs = await db.habitLogs();
    final k = dayKey(now);
    if (!mounted) return;
    setState(() {
      todoAll = todos.length;
      todoDone = todos.where((t) => t.done).length;
      habitAll = hs.length;
      habitDone = hs.where((h) => logs[h.id]?.contains(k) == true).length;
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final all = todoAll + habitAll;
    final done = todoDone + habitDone;
    final p = all == 0 ? 0.0 : done / all;
    return DefaultTabController(
      length: 2,
      initialIndex: widget.initialTab,
      child: Scaffold(
        appBar: AppBar(title: const Text('کارهای روزانه و عادت‌ها')),
        body: Column(children: [
          // سربرگ: تاریخ شمسی + حلقه پیشرفت امروز
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Glass(
              tint: palette[2],
              child: Row(children: [
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(jalaliLong(DateTime.now()),
                            style: const TextStyle(
                                fontSize: 17, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 6),
                        Text(
                            'کارها: ${faNum(todoDone)} از ${faNum(todoAll)}   •   عادت‌ها: ${faNum(habitDone)} از ${faNum(habitAll)}',
                            style: TextStyle(
                                fontSize: 12.5, color: cs.onSurfaceVariant)),
                        const SizedBox(height: 4),
                        Text(
                            all == 0
                                ? 'یک کار یا عادت اضافه کن 🌱'
                                : p >= 1
                                    ? 'همه انجام شد! عالی 🎉'
                                    : 'ادامه بده، داری خوب پیش میری 💪',
                            style: const TextStyle(fontSize: 12.5)),
                      ]),
                ),
                const SizedBox(width: 12),
                Ring(
                  value: p,
                  color: palette[2],
                  size: 72,
                  center: Text('${faNum((p * 100).round())}٪',
                      style: const TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w800)),
                ),
              ]),
            ),
          ),
          const TabBar(tabs: [
            Tab(text: 'کارهای امروز'),
            Tab(text: 'عادت‌ها'),
          ]),
          Expanded(
            child: TabBarView(children: [
              Column(children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: ToolInfo(
                      'کار بنویس و با لمس تیک بزن؛ با نوار هفته بین روزها برو. کارهای انجام‌نشده را می‌توانی یکجا به فردا ببری.'),
                ),
                Expanded(child: TodosBody(onChanged: _stats)),
              ]),
              Column(children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: ToolInfo(
                      'هر روز عادت‌هایت را تیک بزن تا رشته روزهای پیاپی 🔥 بلندتر شود. نقشه ماه نشان می‌دهد چقدر منظم بودی.'),
                ),
                Expanded(child: HabitsBody(onChanged: _stats)),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }
}
