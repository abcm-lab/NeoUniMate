import 'package:flutter/material.dart';

import '../db/app_db.dart';
import '../models/models.dart';
import 'item_forms.dart';
import 'terms_screen.dart' show confirmDelete;

/// تکالیف و امتحان‌های ترم جاری
class TasksScreen extends StatefulWidget {
  final bool embedded; // داخل تب درس‌ها (بدون عنوان)
  const TasksScreen({super.key, this.embedded = false});

  @override
  State<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends State<TasksScreen>
    with SingleTickerProviderStateMixin {
  late final tabs = TabController(length: 2, vsync: this);
  Term? term;
  List<Course> courses = [];
  List<WithCourse<Assignment>> assignments = [];
  List<WithCourse<Exam>> exams = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    tabs.addListener(() => setState(() {}));
    _load();
  }

  @override
  void dispose() {
    tabs.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final db = AppDb.instance;
    final t = await db.activeTerm();
    if (t == null) {
      if (mounted) setState(() => loading = false);
      return;
    }
    final c = await db.courses(t.id!);
    final a = await db.assignmentsOfTerm(t.id!);
    final e = await db.examsOfTerm(t.id!);
    if (!mounted) return;
    setState(() {
      term = t;
      courses = c;
      assignments = a;
      exams = e;
      loading = false;
    });
  }

  Future<void> _editAssignment([Assignment? a]) async {
    final r = await showModalBottomSheet<Assignment>(
        context: context,
        isScrollControlled: true,
        builder: (_) => AssignmentSheet(courses: courses, item: a));
    if (r != null) {
      await AppDb.instance.saveAssignment(r);
      _load();
    }
  }

  Future<void> _editExam([Exam? e]) async {
    final r = await showModalBottomSheet<Exam>(
        context: context,
        isScrollControlled: true,
        builder: (_) => ExamSheet(courses: courses, item: e));
    if (r != null) {
      await AppDb.instance.saveExam(r);
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final canAdd = term != null && courses.isNotEmpty;
    return Scaffold(
      appBar: AppBar(
        title: widget.embedded ? null : const Text('کارها'),
        toolbarHeight: widget.embedded ? 0 : null,
        automaticallyImplyLeading: !widget.embedded,
        bottom: TabBar(controller: tabs, tabs: const [
          Tab(text: 'تکالیف'),
          Tab(text: 'امتحان‌ها'),
        ]),
      ),
      floatingActionButton: canAdd
          ? FloatingActionButton.extended(
              heroTag: 'add_task',
              onPressed: () =>
                  tabs.index == 0 ? _editAssignment() : _editExam(),
              icon: const Icon(Icons.add),
              label: Text(tabs.index == 0 ? 'تکلیف' : 'امتحان'))
          : null,
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : !canAdd
              ? const Center(child: Text('اول یک ترم و چند درس بساز.'))
              : TabBarView(controller: tabs, children: [
                  assignments.isEmpty
                      ? const Center(child: Text('تکلیفی نداری 👌'))
                      : ListView(
                          padding: const EdgeInsets.fromLTRB(8, 8, 8, 90),
                          children: assignments
                              .map((w) => AssignmentTile(
                                    a: w.item,
                                    course: w.course,
                                    onToggle: (v) async {
                                      await AppDb.instance.saveAssignment(
                                          w.item.copyWith(done: v));
                                      _load();
                                    },
                                    onTap: () => _editAssignment(w.item),
                                    onDelete: () async {
                                      if (await confirmDelete(context,
                                          'تکلیف «${w.item.title}» حذف شود؟')) {
                                        await AppDb.instance
                                            .deleteAssignment(w.item.id!);
                                        _load();
                                      }
                                    },
                                  ))
                              .toList()),
                  exams.isEmpty
                      ? const Center(child: Text('امتحانی ثبت نشده.'))
                      : ListView(
                          padding: const EdgeInsets.fromLTRB(8, 8, 8, 90),
                          children: exams
                              .map((w) => ExamTile(
                                    e: w.item,
                                    course: w.course,
                                    onTap: () => _editExam(w.item),
                                    onDelete: () async {
                                      if (await confirmDelete(
                                          context, 'این امتحان حذف شود؟')) {
                                        await AppDb.instance
                                            .deleteExam(w.item.id!);
                                        _load();
                                      }
                                    },
                                  ))
                              .toList()),
                ]),
    );
  }
}
