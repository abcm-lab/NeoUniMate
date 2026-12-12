import 'package:flutter/material.dart';

import '../db/app_db.dart';
import '../models/models.dart';
import '../utils/fa.dart';
import '../widgets/anim.dart';
import '../widgets/glass.dart';

/// شمارش معکوس امتحان‌ها: روزهای مانده با حلقه (۳۰ روز = حلقه خالی)
class ExamCountdownScreen extends StatefulWidget {
  const ExamCountdownScreen({super.key});

  @override
  State<ExamCountdownScreen> createState() => _ExamCountdownScreenState();
}

class _ExamCountdownScreenState extends State<ExamCountdownScreen> {
  List<WithCourse<Exam>> exams = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final t = await AppDb.instance.activeTerm();
    final e = t == null
        ? <WithCourse<Exam>>[]
        : await AppDb.instance.examsOfTerm(t.id!, onlyUpcoming: true);
    if (mounted) {
      setState(() {
        exams = e;
        loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return Scaffold(
      appBar: AppBar(title: const Text('شمارش معکوس امتحان')),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : exams.isEmpty
              ? const Center(child: Text('امتحان پیش رویی ثبت نشده 🎉'))
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  children: stagger(exams.map((w) {
                    final d = w.item.date;
                    final days = DateTime(d.year, d.month, d.day)
                        .difference(today)
                        .inDays;
                    final c = Color(w.course.color);
                    final first = w == exams.first;
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Glass(
                        tint: c,
                        padding: EdgeInsets.all(first ? 20 : 14),
                        child: Row(children: [
                          Ring(
                            value: 1 - (days.clamp(0, 30) / 30),
                            color: c,
                            size: first ? 96 : 66,
                            center: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(days == 0 ? 'امروز' : faNum(days),
                                      style: TextStyle(
                                          fontSize: first
                                              ? (days == 0 ? 18 : 28)
                                              : 18,
                                          fontWeight: FontWeight.w700,
                                          color: c)),
                                  if (days > 0)
                                    const Text('روز',
                                        style: TextStyle(fontSize: 11)),
                                ]),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(w.course.name,
                                    style: TextStyle(
                                        fontSize: first ? 18 : 15,
                                        fontWeight: FontWeight.w700)),
                                Text('امتحان ${w.item.type}'),
                                const SizedBox(height: 4),
                                Text(jalaliWithTime(d),
                                    style: const TextStyle(fontSize: 12)),
                                if (first) ...[
                                  const SizedBox(height: 6),
                                  Text(countdown(d),
                                      style: TextStyle(
                                          color: c,
                                          fontWeight: FontWeight.w700)),
                                ],
                              ],
                            ),
                          ),
                        ]),
                      ),
                    );
                  }).toList()),
                ),
    );
  }
}
