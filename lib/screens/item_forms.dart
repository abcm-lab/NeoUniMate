import 'package:flutter/material.dart';

import '../models/models.dart';
import '../utils/fa.dart';
import '../widgets/jalali_picker.dart';

/// انتخاب تاریخ (شمسی) و ساعت با هم
Future<DateTime?> pickDateTime(BuildContext context, DateTime initial) =>
    pickJalaliDateTime(context, initial);

const priorities = ['کم', 'متوسط', 'زیاد'];
const priorityColors = [Colors.green, Colors.orange, Colors.red];
const examTypes = ['کوییز', 'میان‌ترم', 'پایان‌ترم', 'عملی', 'شفاهی'];

/// انتخاب درس (اگر درس از قبل معلوم نباشد)
class _CoursePicker extends StatelessWidget {
  final List<Course> courses;
  final int? value;
  final ValueChanged<int?> onChanged;
  const _CoursePicker(
      {required this.courses, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<int>(
        value: value,
        decoration: const InputDecoration(labelText: 'درس *'),
        items: courses
            .map((c) => DropdownMenuItem(value: c.id, child: Text(c.name)))
            .toList(),
        onChanged: onChanged,
        validator: (v) => v == null ? 'درس را انتخاب کن' : null,
      );
}

/// فرم تکلیف (برگه پایین)
class AssignmentSheet extends StatefulWidget {
  final List<Course> courses;
  final int? courseId;
  final Assignment? item;
  const AssignmentSheet(
      {super.key, required this.courses, this.courseId, this.item});

  @override
  State<AssignmentSheet> createState() => _AssignmentSheetState();
}

class _AssignmentSheetState extends State<AssignmentSheet> {
  final _key = GlobalKey<FormState>();
  late int? courseId = widget.item?.courseId ?? widget.courseId;
  late final title = TextEditingController(text: widget.item?.title);
  late final details = TextEditingController(text: widget.item?.details);
  late DateTime deadline = widget.item?.deadline ??
      DateTime.now().add(const Duration(days: 7)).copyWith(
          hour: 23, minute: 59, second: 0, millisecond: 0, microsecond: 0);
  late int priority = widget.item?.priority ?? 1;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
          16, 16, 16, 16 + MediaQuery.of(context).viewInsets.bottom),
      child: Form(
        key: _key,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(widget.item == null ? 'تکلیف جدید' : 'ویرایش تکلیف',
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 12),
              if (widget.courseId == null)
                _CoursePicker(
                    courses: widget.courses,
                    value: courseId,
                    onChanged: (v) => setState(() => courseId = v)),
              TextFormField(
                controller: title,
                decoration: const InputDecoration(labelText: 'عنوان *'),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'عنوان لازم است' : null,
              ),
              TextFormField(
                  controller: details,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'توضیحات')),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                icon: const Icon(Icons.event),
                label: Text('مهلت: ${jalaliWithTime(deadline)}'),
                onPressed: () async {
                  final d = await pickDateTime(context, deadline);
                  if (d != null) setState(() => deadline = d);
                },
              ),
              const SizedBox(height: 12),
              SegmentedButton<int>(
                segments: List.generate(
                    3,
                    (i) => ButtonSegment(
                        value: i, label: Text('اولویت ${priorities[i]}'))),
                selected: {priority},
                onSelectionChanged: (s) => setState(() => priority = s.first),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () {
                  if (!_key.currentState!.validate()) return;
                  Navigator.pop(
                      context,
                      Assignment(
                        id: widget.item?.id,
                        courseId: courseId!,
                        title: title.text.trim(),
                        details: details.text.trim(),
                        deadline: deadline,
                        priority: priority,
                        done: widget.item?.done ?? false,
                      ));
                },
                child: const Text('ثبت'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// فرم امتحان (برگه پایین)
class ExamSheet extends StatefulWidget {
  final List<Course> courses;
  final int? courseId;
  final Exam? item;
  const ExamSheet({super.key, required this.courses, this.courseId, this.item});

  @override
  State<ExamSheet> createState() => _ExamSheetState();
}

class _ExamSheetState extends State<ExamSheet> {
  final _key = GlobalKey<FormState>();
  late int? courseId = widget.item?.courseId ?? widget.courseId;
  late String type = widget.item?.type ?? examTypes[1];
  late final topics = TextEditingController(text: widget.item?.topics);
  late final place = TextEditingController(text: widget.item?.place);
  late DateTime date = widget.item?.date ??
      DateTime.now().add(const Duration(days: 14)).copyWith(
          hour: 9, minute: 0, second: 0, millisecond: 0, microsecond: 0);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
          16, 16, 16, 16 + MediaQuery.of(context).viewInsets.bottom),
      child: Form(
        key: _key,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(widget.item == null ? 'امتحان جدید' : 'ویرایش امتحان',
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 12),
              if (widget.courseId == null)
                _CoursePicker(
                    courses: widget.courses,
                    value: courseId,
                    onChanged: (v) => setState(() => courseId = v)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                children: examTypes
                    .map((t) => ChoiceChip(
                        label: Text(t),
                        selected: type == t,
                        onSelected: (_) => setState(() => type = t)))
                    .toList(),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                icon: const Icon(Icons.event),
                label: Text('زمان: ${jalaliWithTime(date)}'),
                onPressed: () async {
                  final d = await pickDateTime(context, date);
                  if (d != null) setState(() => date = d);
                },
              ),
              TextFormField(
                  controller: topics,
                  maxLines: 3,
                  decoration: const InputDecoration(
                      labelText: 'مباحث امتحان', hintText: 'فصل ۱ تا ۴ ...')),
              TextFormField(
                  controller: place,
                  decoration: const InputDecoration(labelText: 'محل برگزاری')),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () {
                  if (!_key.currentState!.validate()) return;
                  Navigator.pop(
                      context,
                      Exam(
                        id: widget.item?.id,
                        courseId: courseId!,
                        type: type,
                        date: date,
                        topics: topics.text.trim(),
                        place: place.text.trim(),
                      ));
                },
                child: const Text('ثبت'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// ردیف نمایش تکلیف
class AssignmentTile extends StatelessWidget {
  final Assignment a;
  final Course? course;
  final ValueChanged<bool> onToggle;
  final VoidCallback onTap;
  final VoidCallback onDelete;
  const AssignmentTile(
      {super.key,
      required this.a,
      this.course,
      required this.onToggle,
      required this.onTap,
      required this.onDelete});

  @override
  Widget build(BuildContext context) {
    final late = !a.done && a.deadline.isBefore(DateTime.now());
    return Card(
      child: ListTile(
        leading:
            Checkbox(value: a.done, onChanged: (v) => onToggle(v ?? false)),
        title: Text(a.title,
            style: TextStyle(
                decoration: a.done ? TextDecoration.lineThrough : null)),
        subtitle: Text(
            [
              if (course != null) course!.name,
              a.done ? 'انجام شد' : countdown(a.deadline),
            ].join(' • '),
            style: TextStyle(color: late ? Colors.red : null)),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.flag, color: priorityColors[a.priority], size: 18),
          IconButton(
              icon: const Icon(Icons.delete_outline), onPressed: onDelete),
        ]),
        onTap: onTap,
      ),
    );
  }
}

/// ردیف نمایش امتحان
class ExamTile extends StatelessWidget {
  final Exam e;
  final Course? course;
  final VoidCallback onTap;
  final VoidCallback onDelete;
  const ExamTile(
      {super.key,
      required this.e,
      this.course,
      required this.onTap,
      required this.onDelete});

  @override
  Widget build(BuildContext context) {
    final past = e.date.isBefore(DateTime.now());
    return Opacity(
      opacity: past ? 0.5 : 1,
      child: Card(
        child: ListTile(
          leading: const Icon(Icons.quiz_outlined),
          title: Text('${e.type}${course != null ? ' • ${course!.name}' : ''}'),
          subtitle: Text([
            '${jalaliWithTime(e.date)} (${countdown(e.date)})',
            if (e.topics?.isNotEmpty == true) 'مباحث: ${e.topics}',
            if (e.place?.isNotEmpty == true) 'محل: ${e.place}',
          ].join('\n')),
          isThreeLine:
              e.topics?.isNotEmpty == true || e.place?.isNotEmpty == true,
          trailing: IconButton(
              icon: const Icon(Icons.delete_outline), onPressed: onDelete),
          onTap: onTap,
        ),
      ),
    );
  }
}
