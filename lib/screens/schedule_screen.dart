import 'package:flutter/material.dart';

import '../db/app_db.dart';
import '../models/models.dart';
import '../utils/fa.dart';
import '../services/pdf_export.dart';
import '../settings.dart';
import '../tools/date_tools.dart';
import 'calendar_screen.dart';
import 'tab_settings.dart';

/// برنامه هفتگی کلاس‌ها (شنبه تا جمعه)
class ScheduleScreen extends StatefulWidget {
  const ScheduleScreen({super.key});

  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends State<ScheduleScreen> {
  List<SessionView> all = [];
  bool hasTerm = true;
  String termName = '';
  late int view = appSettings.scheduleView; // ۰ هفتگی، ۱ تقویم

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final t = await AppDb.instance.activeTerm();
    final s = t == null
        ? <SessionView>[]
        : await AppDb.instance.sessionsOfTerm(t.id!);
    if (mounted) {
      setState(() {
        hasTerm = t != null;
        termName = t?.name ?? '';
        all = s;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final todayIdx = faWeekdayIndex(DateTime.now());
    const parity = ['', ' • فرد', ' • زوج'];
    final days = appSettings.scheduleHideFriday ? 6 : 7;
    final toggle = Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: SegmentedButton<int>(
        segments: const [
          ButtonSegment(
              value: 0,
              icon: Icon(Icons.view_week_outlined),
              label: Text('هفتگی')),
          ButtonSegment(
              value: 1,
              icon: Icon(Icons.calendar_month_outlined),
              label: Text('تقویم و رویدادها')),
        ],
        selected: {view},
        onSelectionChanged: (v) => setState(() => view = v.first),
      ),
    );
    final actions = <Widget>[
      IconButton(
        tooltip: 'ابزار تاریخ (فاصله و تبدیل)',
        icon: const Icon(Icons.date_range_outlined),
        onPressed: () => Navigator.push(context,
            MaterialPageRoute(builder: (_) => const DateToolsScreen())),
      ),
      IconButton(
        tooltip: 'تنظیمات این بخش',
        icon: const Icon(Icons.tune),
        onPressed: () => showTabSettings(context, 'schedule'),
      ),
    ];
    if (view == 1) {
      return Scaffold(
        appBar: AppBar(title: const Text('برنامه'), actions: actions),
        body: Column(children: [
          toggle,
          const Expanded(child: CalendarScreen(embedded: true)),
        ]),
      );
    }
    return DefaultTabController(
      length: days,
      initialIndex: todayIdx.clamp(0, days - 1),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('برنامه'),
          actions: [
            ...actions,
            IconButton(
              tooltip: 'خروجی PDF',
              icon: const Icon(Icons.picture_as_pdf_outlined),
              onPressed: all.isEmpty
                  ? null
                  : () async {
                      try {
                        await exportSchedulePdf(termName, all);
                      } catch (e) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('ساخت PDF نشد: $e')));
                        }
                      }
                    },
            ),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(108),
            child: Column(children: [
              toggle,
              TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: List.generate(days, (i) {
              final n = all.where((s) => s.session.weekday == i).length;
              return Tab(
                  text: n == 0 ? weekDays[i] : '${weekDays[i]} (${faNum(n)})');
            }),
              ),
            ]),
          ),
        ),
        body: !hasTerm
            ? const Center(child: Text('اول یک ترم بساز.'))
            : TabBarView(
                children: List.generate(days, (i) {
                  final day = all.where((s) => s.session.weekday == i).toList();
                  if (day.isEmpty) {
                    return const Center(child: Text('کلاسی نداری.'));
                  }
                  final nowMin =
                      DateTime.now().hour * 60 + DateTime.now().minute;
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                    children: day.map((s) {
                      final c = Color(s.course.color);
                      final live = i == todayIdx &&
                          s.session.startMin <= nowMin &&
                          s.session.endMin > nowMin;
                      // خط زمانی: ساعت در کنار، کارت رنگی درس
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: 52,
                              child: Column(children: [
                                Text(minutesToText(s.session.startMin),
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700)),
                                Text(minutesToText(s.session.endMin),
                                    style: const TextStyle(fontSize: 12)),
                              ]),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: c.withOpacity(.14),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: IntrinsicHeight(
                                  child: Row(children: [
                                    Container(
                                        width: 5,
                                        decoration: BoxDecoration(
                                            color: c,
                                            borderRadius:
                                                BorderRadius.circular(4))),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(children: [
                                            Expanded(
                                              child: Text(s.course.name,
                                                  style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      fontSize: 16)),
                                            ),
                                            if (live)
                                              const Icon(Icons.sensors,
                                                  color: Colors.green,
                                                  size: 20),
                                          ]),
                                          const SizedBox(height: 4),
                                          Text(
                                              [
                                                if ((s.course.teacher ?? '')
                                                    .isNotEmpty)
                                                  s.course.teacher!,
                                                if (parity[s.session.weekParity]
                                                    .isNotEmpty)
                                                  parity[s.session.weekParity]
                                                      .replaceAll(
                                                          ' • ', 'هفته '),
                                              ].join(' • '),
                                              style: const TextStyle(
                                                  fontSize: 13)),
                                        ],
                                      ),
                                    ),
                                  ]),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  );
                }),
              ),
      ),
    );
  }
}
