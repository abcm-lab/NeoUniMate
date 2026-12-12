import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../db/app_db.dart';
import '../models/models.dart';
import '../utils/fa.dart';
import '../widgets/jalali_picker.dart';

/// بخش «دفتر حضور و غیاب» در صفحه درس
class AttendanceSection extends StatefulWidget {
  final Course course;
  final VoidCallback onChanged; // تا شمارنده غیبت بالای صفحه تازه شود
  const AttendanceSection(
      {super.key, required this.course, required this.onChanged});

  @override
  State<AttendanceSection> createState() => _AttendanceSectionState();
}

class _AttendanceSectionState extends State<AttendanceSection> {
  List<Attendance> list = [];
  bool showAll = false;
  static const colors = [Colors.green, Colors.red, Colors.orange];
  static const icons = [Icons.check_circle, Icons.cancel, Icons.watch_later];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final l = await AppDb.instance.attendanceOf(widget.course.id!);
    if (mounted) setState(() => list = l);
  }

  Future<void> _add([Attendance? old]) async {
    var date = old?.date ?? DateTime.now();
    var status = old?.status ?? 0;
    final note = TextEditingController(text: old?.note);
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => Padding(
          padding: EdgeInsets.fromLTRB(
              16, 0, 16, 16 + MediaQuery.of(ctx).viewInsets.bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(old == null ? 'ثبت جلسه' : 'ویرایش جلسه',
                  style: Theme.of(ctx).textTheme.titleLarge),
              const SizedBox(height: 8),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.event),
                title: Text(jalaliLong(date)),
                onTap: () async {
                  final d = await showJalaliDatePicker(ctx, initial: date);
                  if (d != null) set(() => date = d);
                },
              ),
              SegmentedButton<int>(
                showSelectedIcon: false,
                segments: List.generate(
                    3,
                    (i) => ButtonSegment(
                        value: i,
                        icon: Icon(icons[i], color: colors[i]),
                        label: Text(Attendance.labels[i]))),
                selected: {status},
                onSelectionChanged: (v) => set(() => status = v.first),
              ),
              const SizedBox(height: 12),
              TextField(
                  controller: note,
                  decoration:
                      const InputDecoration(labelText: 'توضیح (اختیاری)')),
              const SizedBox(height: 16),
              FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('ذخیره')),
            ],
          ),
        ),
      ),
    );
    if (ok != true) return;
    await AppDb.instance.saveAttendance(Attendance(
        id: old?.id,
        courseId: widget.course.id!,
        date: date,
        status: status,
        note: note.text.trim()));
    await _load();
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final counts =
        List.generate(3, (i) => list.where((a) => a.status == i).length);
    final total = list.length;
    final shown = showAll ? list : list.take(5).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.only(top: 16),
        child: Row(children: [
          const Expanded(
              child: Text('دفتر حضور و غیاب',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
          TextButton.icon(
              onPressed: _add,
              icon: const Icon(Icons.add),
              label: const Text('جلسه')),
        ]),
      ),
      if (total == 0)
        const Padding(
            padding: EdgeInsets.all(12),
            child: Text('هر جلسه را ثبت کن تا غیبت‌ها خودکار شمرده شوند.'))
      else ...[
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(children: [
              // نوار درصد حضور
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Row(
                    children: List.generate(
                        3,
                        (i) => counts[i] == 0
                            ? const SizedBox()
                            : Expanded(
                                flex: counts[i],
                                child:
                                    Container(height: 10, color: colors[i])))),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: List.generate(
                    3,
                    (i) => Text('${Attendance.labels[i]}: ${faNum(counts[i])}',
                        style: TextStyle(
                            color: colors[i], fontWeight: FontWeight.w700))),
              ),
              const SizedBox(height: 6),
              Text(
                  'حضور: ${faNum(((counts[0] + counts[2]) * 100 / total).round())}٪ از ${faNum(total)} جلسه',
                  style: const TextStyle(fontSize: 12)),
            ]),
          ),
        ),
        ...shown.map((a) => Card(
              child: ListTile(
                leading: Icon(icons[a.status], color: colors[a.status]),
                title: Text(jalaliLong(a.date)),
                subtitle: a.note.isEmpty ? null : Text(a.note),
                trailing: Text(Attendance.labels[a.status]),
                onTap: () => _add(a),
                onLongPress: () async {
                  await AppDb.instance.deleteAttendance(a);
                  await _load();
                  widget.onChanged();
                },
              ),
            )),
        if (list.length > 5)
          TextButton(
              onPressed: () => setState(() => showAll = !showAll),
              child: Text(
                  showAll ? 'نمایش کمتر' : 'همه ${faNum(list.length)} جلسه')),
        const Text('برای حذف یک جلسه، رویش نگه دار.',
            textAlign: TextAlign.center, style: TextStyle(fontSize: 11)),
      ],
    ]);
  }
}

/// بخش «لینک‌ها» در صفحه درس (لمس = کپی)
class LinksSection extends StatefulWidget {
  final int courseId;
  const LinksSection({super.key, required this.courseId});

  @override
  State<LinksSection> createState() => _LinksSectionState();
}

class _LinksSectionState extends State<LinksSection> {
  List<CourseLink> links = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final l = await AppDb.instance.linksOf(widget.courseId);
    if (mounted) setState(() => links = l);
  }

  Future<void> _edit([CourseLink? old]) async {
    final title = TextEditingController(text: old?.title);
    final url = TextEditingController(text: old?.url);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(old == null ? 'لینک جدید' : 'ویرایش لینک'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
              controller: title,
              autofocus: true,
              decoration: const InputDecoration(
                  labelText: 'عنوان', hintText: 'گروه تلگرام کلاس')),
          const SizedBox(height: 10),
          TextField(
              controller: url,
              textDirection: TextDirection.ltr,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(labelText: 'آدرس')),
        ]),
        actions: [
          if (old != null)
            TextButton(
                onPressed: () async {
                  await AppDb.instance.deleteLink(old.id!);
                  if (ctx.mounted) Navigator.pop(ctx, false);
                  _load();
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
    );
    if (ok != true || url.text.trim().isEmpty) return;
    await AppDb.instance.saveLink(CourseLink(
        id: old?.id,
        courseId: widget.courseId,
        title: title.text.trim().isEmpty ? url.text.trim() : title.text.trim(),
        url: url.text.trim()));
    _load();
  }

  IconData _icon(String u) {
    final s = u.toLowerCase();
    if (s.contains('t.me') || s.contains('telegram')) return Icons.send;
    if (s.contains('drive') || s.contains('dropbox')) {
      return Icons.cloud_outlined;
    }
    if (s.contains('youtube') || s.contains('aparat')) {
      return Icons.play_circle_outline;
    }
    if (s.contains('lms') || s.contains('moodle') || s.contains('vu.')) {
      return Icons.school_outlined;
    }
    return Icons.link;
  }

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.only(top: 16),
        child: Row(children: [
          const Expanded(
              child: Text('لینک‌ها',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
          TextButton.icon(
              onPressed: _edit,
              icon: const Icon(Icons.add),
              label: const Text('لینک')),
        ]),
      ),
      if (links.isEmpty)
        const Padding(
            padding: EdgeInsets.all(12),
            child: Text('سامانه درس، گروه کلاس، فایل‌ها...')),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: links
            .map((l) => ActionChip(
                  avatar: Icon(_icon(l.url), size: 18),
                  label: Text(l.title),
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: l.url));
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                          content:
                              Text('لینک کپی شد؛ در مرورگر جای‌گذاری کن')));
                    }
                  },
                ))
            .toList(),
      ),
      if (links.isNotEmpty)
        TextButton(
            onPressed: () async {
              final l = await showModalBottomSheet<CourseLink>(
                context: context,
                builder: (ctx) => SafeArea(
                  child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: links
                          .map((l) => ListTile(
                                leading: Icon(_icon(l.url)),
                                title: Text(l.title),
                                subtitle: Text(l.url,
                                    textDirection: TextDirection.ltr,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis),
                                onTap: () => Navigator.pop(ctx, l),
                              ))
                          .toList()),
                ),
              );
              if (l != null) _edit(l);
            },
            child: const Text('ویرایش لینک‌ها')),
    ]);
  }
}
