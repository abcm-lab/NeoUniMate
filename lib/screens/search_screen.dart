import 'dart:async';

import 'package:flutter/material.dart';

import '../db/app_db.dart';
import '../widgets/anim.dart';
import 'courses_screen.dart' show CourseDetail;
import 'notes_screen.dart' show NoteEditor;
import '../tools/daily_hub.dart';
import '../tools/flashcards.dart';

/// جستجوی سراسری در درس‌ها، تکالیف، امتحان‌ها و یادداشت‌ها
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final q = TextEditingController();
  Map<String, List<Map<String, Object?>>> res = {};
  Timer? _deb;

  static const _meta = {
    'course': (Icons.menu_book_outlined, 'درس‌ها'),
    'assignment': (Icons.assignment_outlined, 'تکالیف'),
    'exam': (Icons.quiz_outlined, 'امتحان‌ها'),
    'note': (Icons.sticky_note_2_outlined, 'یادداشت‌ها'),
    'file': (Icons.attach_file, 'فایل‌ها و جزوه‌ها'),
    'card': (Icons.style_outlined, 'فلش‌کارت‌ها'),
    'todo': (Icons.checklist_rounded, 'کارهای روزانه'),
  };

  void _search(String text) {
    _deb?.cancel();
    _deb = Timer(const Duration(milliseconds: 250), () async {
      final t = text.trim();
      final r = t.isEmpty
          ? <String, List<Map<String, Object?>>>{}
          : await AppDb.instance.searchAll(t);
      if (mounted) setState(() => res = r);
    });
  }

  @override
  void dispose() {
    _deb?.cancel();
    super.dispose();
  }

  Future<void> _open(String kind, Map<String, Object?> row) async {
    final db = AppDb.instance;
    Widget? page;
    if (kind == 'note') {
      final n = await db.noteById(row['id'] as int);
      if (n != null) page = NoteEditor(note: n);
    } else if (kind == 'card') {
      page = const DecksScreen();
    } else if (kind == 'todo') {
      page = const DailyHubScreen();
    } else {
      final id = kind == 'course' ? row['id'] as int : row['course_id'] as int;
      final c = await db.courseById(id);
      if (c != null) page = CourseDetail(course: c);
    }
    if (page != null && mounted) {
      await Navigator.push(context, MaterialPageRoute(builder: (_) => page!));
      _search(q.text);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final total = res.values.fold<int>(0, (a, b) => a + b.length);
    final items = <Widget>[];
    res.forEach((kind, rows) {
      if (rows.isEmpty) return;
      final m = _meta[kind]!;
      items.add(Padding(
        padding: const EdgeInsets.fromLTRB(4, 16, 4, 6),
        child: Text('${m.$2} (${rows.length})',
            style: const TextStyle(fontWeight: FontWeight.w700)),
      ));
      for (final r in rows) {
        final sub = (r['sub'] as String?) ?? '';
        items.add(Card(
          child: ListTile(
            leading: Icon(m.$1, color: cs.primary),
            title: Text((r['title'] as String?)?.isNotEmpty == true
                ? r['title'] as String
                : 'بدون عنوان'),
            subtitle: sub.isEmpty
                ? null
                : Text(sub.replaceAll('\n', ' '),
                    maxLines: 1, overflow: TextOverflow.ellipsis),
            onTap: () => _open(kind, r),
          ),
        ));
      }
    });
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: TextField(
          controller: q,
          autofocus: true,
          onChanged: _search,
          decoration: const InputDecoration(
              hintText: 'جستجو در همه‌چیز...', prefixIcon: Icon(Icons.search)),
        ),
        actions: const [SizedBox(width: 12)],
      ),
      body: q.text.trim().isEmpty
          ? Center(
              child: Text('درس، استاد، تکلیف، یادداشت، فایل، فلش‌کارت یا کار روزانه',
                  style: TextStyle(color: cs.onSurfaceVariant)))
          : total == 0
              ? const Center(child: Text('چیزی پیدا نشد 🔍'))
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  children: stagger(items)),
    );
  }
}
