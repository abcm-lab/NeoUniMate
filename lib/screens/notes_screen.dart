import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../db/app_db.dart';
import '../models/models.dart';
import '../services/audio_notes.dart';
import '../services/backup.dart' show shareText;
import '../services/pdf_export.dart';
import '../tools/mindmap.dart' show MindMapListScreen;
import '../utils/fa.dart';
import '../widgets/anim.dart';
import '../widgets/glass.dart';
import '../widgets/jalali_picker.dart';
import 'note_editor.dart';
import 'terms_screen.dart' show confirmDelete;

// برای سازگاری: صفحه‌های دیگر NoteEditor را از این فایل می‌گیرند
export 'note_editor.dart';

/// فهرست یادداشت‌ها (نسخه ۰.۱۲ — خلوت‌تر):
/// جستجوی باریک بالا، چیپ‌های فیلتر (همه/سنجاق/پوشه/برچسب/نوع/سطل)،
/// کارت‌های کوچک دوستونه با اسنیپت دوخطی
class NotesScreen extends StatefulWidget {
  const NotesScreen({super.key});

  @override
  State<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends State<NotesScreen> {
  final search = TextEditingController();
  List<Note> all = []; // نتیجه جستجو + پوشه
  List<String> folders = [];
  Map<int, String> kinds = {};
  Map<int, String> courseNames = {};
  Map<int, int> audioCounts = {};
  String? folder; // null = همه
  String? tag; // فیلتر برچسب
  String? kindFilter; // فیلتر نوع یادداشت
  // حالت چیپ‌ها: all, pinned, folders, tags, kinds, trash
  String mode = 'all';
  bool _purged = false;
  String sort = 'updated';
  bool grid = true;
  bool showInfo = false;

  @override
  void initState() {
    super.initState();
    _prefs();
    _load();
  }

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  Future<void> _prefs() async {
    final db = AppDb.instance;
    final g = await db.getSetting('notes_view');
    final s = await db.getSetting('notes_sort');
    if (!mounted) return;
    setState(() {
      grid = g != 'list';
      sort = s ?? 'updated';
    });
  }

  Future<void> _load() async {
    final db = AppDb.instance;
    // پاک‌سازی خودکار: یادداشت‌های بیش از ۳۰ روز در سطل
    if (!_purged) {
      _purged = true;
      for (final id in await db.oldTrash(30)) {
        await AudioNotes.deleteAllFor(id);
        await db.deleteNote(id);
      }
    }
    final trash = mode == 'trash';
    final n = await db.notes(
        query: search.text, folder: trash ? null : folder, trash: trash);
    final f = await db.noteFolders();
    final k = await noteKindsMap();
    final c = await db.allCourses();
    final a = await AudioNotes.counts();
    if (!mounted) return;
    setState(() {
      all = n;
      folders = f;
      kinds = k;
      courseNames = {for (final x in c) x.id!: x.name};
      audioCounts = a;
      if (folder != null && !f.contains(folder)) folder = null;
    });
  }

  /// فیلتر برچسب + مرتب‌سازی (سنجاق‌شده‌ها همیشه اول)
  List<Note> get notes {
    final l = all
        .where((n) =>
            (tag == null || n.tags.contains(tag)) &&
            (kindFilter == null || (kinds[n.id] ?? '') == kindFilter) &&
            (mode != 'pinned' || n.pinned))
        .toList();
    int by(Note a, Note b) {
      switch (sort) {
        case 'title':
          return a.title.compareTo(b.title);
        case 'kind':
          return (kinds[a.id] ?? '').compareTo(kinds[b.id] ?? '');
        case 'course':
          return (courseNames[a.courseId] ?? '\uffff')
              .compareTo(courseNames[b.courseId] ?? '\uffff');
        case 'oldest':
          return a.updated.compareTo(b.updated);
      }
      return b.updated.compareTo(a.updated);
    }

    l.sort((a, b) {
      if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
      final r = by(a, b);
      return r != 0 ? r : b.updated.compareTo(a.updated);
    });
    return l;
  }

  List<String> get allTags {
    final s = <String>{};
    for (final n in all) {
      s.addAll(n.tags);
    }
    return s.toList()..sort();
  }

  Future<void> _open(Note? n,
      {String? title, String? body, String? kind, int? courseId}) async {
    await Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => NoteEditor(
                note: n,
                folder: folder,
                initialTitle: title,
                initialBody: body,
                kind: n == null ? (kind ?? '') : kinds[n.id],
                courseId: courseId)));
    _load();
  }

  /// انتخاب قالب برای یادداشت جدید
  Future<void> _new() async {
    final k = await showModalBottomSheet<NoteKind>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('یادداشت جدید',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 1,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                for (final k in noteKinds)
                  Glass(
                    tint: k.color,
                    radius: 20,
                    padding: const EdgeInsets.all(8),
                    onTap: () => Navigator.pop(ctx, k),
                    child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          IconBadge(k.icon, k.color, size: 40),
                          const SizedBox(height: 8),
                          Text(k.label,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                  fontSize: 12, fontWeight: FontWeight.w600)),
                        ]),
                  ),
              ],
            ),
          ]),
        ),
      ),
    );
    if (k == null || !mounted) return;
    if (k.key.isEmpty) {
      _open(null, kind: '');
      return;
    }
    final r = await _templateForm(k);
    if (r == null || !mounted) return;
    final course = r.courseId == null ? null : courseNames[r.courseId];
    final t = [
      k.label,
      if (r.topic.isNotEmpty) r.topic else if (course != null) course,
    ].join(' — ');
    _open(null,
        title: t,
        body: kindTemplate(k.key, topic: r.topic, date: r.date),
        kind: k.key,
        courseId: r.courseId);
  }

  /// فرم کوچک قالب: درس، موضوع، تاریخ جلسه (برای جزوه کلاس)
  Future<({int? courseId, String topic, DateTime? date})?> _templateForm(
      NoteKind k) async {
    final t = await AppDb.instance.activeTerm();
    final cs = t == null ? <Course>[] : await AppDb.instance.courses(t.id!);
    if (!mounted) return null;
    final topic = TextEditingController();
    int? course;
    DateTime date = DateTime.now();
    final res = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Row(children: [
            Icon(k.icon, color: k.color),
            const SizedBox(width: 8),
            Text(k.label),
          ]),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            DropdownButtonFormField<int?>(
              value: course,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'درس (ترم جاری)'),
              items: [
                const DropdownMenuItem(value: null, child: Text('بدون درس')),
                ...cs.map(
                    (c) => DropdownMenuItem(value: c.id, child: Text(c.name))),
              ],
              onChanged: (v) => setD(() => course = v),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: topic,
              decoration: InputDecoration(
                  labelText: k.key == 'todo' ? 'عنوان فهرست' : 'موضوع'),
            ),
            if (k.key == 'class') ...[
              const SizedBox(height: 12),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.event_outlined),
                title: const Text('تاریخ جلسه'),
                subtitle: Text(jalaliLong(date)),
                onTap: () async {
                  final d = await showJalaliDatePicker(ctx, initial: date);
                  if (d != null) setD(() => date = d);
                },
              ),
            ],
          ]),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('انصراف')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('ساختن')),
          ],
        ),
      ),
    );
    final tp = topic.text.trim();
    topic.dispose();
    if (res != true) return null;
    return (courseId: course, topic: tp, date: k.key == 'class' ? date : null);
  }

  // ---------- کارهای روی یک یادداشت ----------
  Future<void> _actions(Note n) async {
    final v = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(n.title.isEmpty ? 'بدون عنوان' : n.title,
                style: const TextStyle(fontWeight: FontWeight.w700)),
            _tile(
                ctx,
                'pin',
                n.pinned ? Icons.push_pin : Icons.push_pin_outlined,
                n.pinned ? 'برداشتن سنجاق' : 'سنجاق'),
            _tile(ctx, 'dup', Icons.copy_outlined, 'کپی گرفتن (تکثیر)'),
            _tile(ctx, 'move', Icons.drive_file_move_outline, 'انتقال به پوشه'),
            _tile(ctx, 'course', Icons.menu_book, 'اتصال به درس'),
            _tile(ctx, 'share', Icons.share_outlined, 'ارسال'),
            _tile(ctx, 'copy', Icons.copy_all_outlined, 'کپی متن'),
            _tile(ctx, 'pdf', Icons.picture_as_pdf_outlined, 'خروجی PDF'),
            _tile(ctx, 'delete', Icons.delete_outline, 'حذف'),
          ]),
        ),
      ),
    );
    if (v == null || !mounted) return;
    final db = AppDb.instance;
    final text = '${n.title}\n\n${n.body}'.trim();
    switch (v) {
      case 'pin':
        await db.saveNote(n.copyWith(pinned: !n.pinned));
      case 'dup':
        final id = await db.saveNote(_with(n,
            id: null, title: '${n.title} (کپی)', updated: DateTime.now()));
        await setNoteKind(id, kinds[n.id] ?? '');
      case 'move':
        final f = await _pickFolder(n.folder);
        if (f != null) await db.saveNote(_with(n, folder: f));
      case 'course':
        final c = await _pickCourse(n.courseId);
        if (c != null) {
          await db.saveNote(
              _with(n, courseId: c == -1 ? null : c, clearCourse: c == -1));
        }
      case 'share':
        await shareText(text, subject: n.title);
      case 'copy':
        await Clipboard.setData(ClipboardData(text: text));
        if (mounted) _snack('کپی شد');
      case 'pdf':
        try {
          await exportNotePdf(n.title, n.body);
        } catch (e) {
          _snack('ساخت PDF نشد: $e');
        }
      case 'delete':
        // حذف = انتقال به سطل (۳۰ روز قابل برگشت)
        await db.trashNote(n.id!, true);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: const Text('به سطل رفت'),
            action: SnackBarAction(
                label: 'برگردان',
                onPressed: () async {
                  await db.trashNote(n.id!, false);
                  _load();
                }),
          ));
        }
    }
    _load();
  }

  /// کارهای یادداشتِ داخل سطل: برگرداندن یا حذف همیشگی
  Future<void> _trashActions(Note n) async {
    final v = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(n.title.isEmpty ? 'بدون عنوان' : n.title,
              style: const TextStyle(fontWeight: FontWeight.w700)),
          _tile(ctx, 'restore', Icons.restore, 'برگرداندن از سطل'),
          _tile(ctx, 'kill', Icons.delete_forever_outlined, 'حذف همیشگی'),
        ]),
      ),
    );
    if (v == null || !mounted) return;
    final db = AppDb.instance;
    if (v == 'restore') {
      await db.trashNote(n.id!, false);
    } else if (await confirmDelete(context, 'برای همیشه حذف شود؟')) {
      await AudioNotes.deleteAllFor(n.id!);
      await db.deleteNote(n.id!);
    }
    _load();
  }

  Future<void> _emptyTrash() async {
    if (all.isEmpty) return;
    if (!await confirmDelete(
        context, '${faNum(all.length)} یادداشت سطل برای همیشه حذف شود؟')) {
      return;
    }
    for (final n in all) {
      await AudioNotes.deleteAllFor(n.id!);
      await AppDb.instance.deleteNote(n.id!);
    }
    _load();
  }

  void _snack(String s) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));
  }

  Widget _tile(BuildContext ctx, String v, IconData i, String t) => ListTile(
      leading: Icon(i), title: Text(t), onTap: () => Navigator.pop(ctx, v));

  /// نسخه تغییریافته یک یادداشت (Note فقط copyWith(pinned) دارد)
  Note _with(Note n,
          {Object? id = '',
          String? title,
          String? folder,
          int? courseId,
          bool clearCourse = false,
          DateTime? updated}) =>
      Note(
        id: id == '' ? n.id : id as int?,
        title: title ?? n.title,
        body: n.body,
        folder: folder ?? n.folder,
        tags: n.tags,
        color: n.color,
        pinned: n.pinned,
        courseId: clearCourse ? null : (courseId ?? n.courseId),
        updated: updated ?? n.updated,
      );

  Future<String?> _pickFolder(String current) async {
    final c = TextEditingController(text: current);
    final r = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('انتقال به پوشه'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
              controller: c,
              autofocus: true,
              decoration: const InputDecoration(
                  labelText: 'نام پوشه (خالی = بدون پوشه)')),
          if (folders.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final f in folders)
                ActionChip(
                    avatar: const Icon(Icons.folder_outlined, size: 18),
                    label: Text(f),
                    onPressed: () => Navigator.pop(ctx, f)),
            ]),
          ],
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('انصراف')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, c.text.trim()),
              child: const Text('انتقال')),
        ],
      ),
    );
    c.dispose();
    return r;
  }

  /// -1 = بدون درس
  Future<int?> _pickCourse(int? current) async {
    final t = await AppDb.instance.activeTerm();
    final cs = t == null ? <Course>[] : await AppDb.instance.courses(t.id!);
    if (!mounted) return null;
    if (cs.isEmpty) {
      _snack('ترم جاری درسی ندارد');
      return null;
    }
    return showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          ListTile(
              leading: const Icon(Icons.link_off),
              title: const Text('بدون درس'),
              onTap: () => Navigator.pop(ctx, -1)),
          for (final c in cs)
            ListTile(
              leading: Icon(Icons.circle, color: Color(c.color), size: 16),
              title: Text(c.name),
              trailing: c.id == current ? const Icon(Icons.check) : null,
              onTap: () => Navigator.pop(ctx, c.id),
            ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final list = notes;
    final tags = allTags;
    final trash = mode == 'trash';
    final usedKinds = noteKinds
        .where((k) => all.any((n) => (kinds[n.id] ?? '') == k.key))
        .toList();
    return Scaffold(
      appBar: AppBar(
        title: Text(trash ? 'سطل یادداشت' : 'یادداشت‌ها'),
        actions: [
          if (trash)
            TextButton(onPressed: _emptyTrash, child: const Text('خالی کردن'))
          else ...[
            IconButton(
              tooltip: 'نقشه ذهنی',
              icon: const Icon(Icons.account_tree_outlined),
              onPressed: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const MindMapListScreen())),
            ),
            PopupMenuButton<String>(
              tooltip: 'نما و مرتب‌سازی',
              icon: const Icon(Icons.sort),
              onSelected: (v) {
                if (v == 'view') {
                  setState(() => grid = !grid);
                  AppDb.instance
                      .setSetting('notes_view', grid ? 'grid' : 'list');
                  return;
                }
                if (v == 'info') {
                  setState(() => showInfo = !showInfo);
                  return;
                }
                setState(() => sort = v);
                AppDb.instance.setSetting('notes_sort', v);
              },
              itemBuilder: (_) => [
                PopupMenuItem(
                    value: 'view',
                    child: Text(grid ? 'نمای فهرستی' : 'نمای دوستونه')),
                const PopupMenuItem(value: 'info', child: Text('راهنما')),
                const PopupMenuDivider(),
                for (final s in const [
                  ('updated', 'تازه‌ترین'),
                  ('oldest', 'قدیمی‌ترین'),
                  ('title', 'عنوان'),
                  ('kind', 'نوع'),
                  ('course', 'درس'),
                ])
                  CheckedPopupMenuItem(
                      value: s.$1, checked: sort == s.$1, child: Text(s.$2)),
              ],
            ),
          ],
        ],
      ),
      floatingActionButton: trash
          ? null
          : FloatingActionButton.extended(
              onPressed: _new,
              icon: const Icon(Icons.edit_note),
              label: const Text('یادداشت')),
      body: Column(children: [
        if (showInfo)
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Glass(
              padding: EdgeInsets.all(12),
              child: Text(
                  'جزوه، خلاصه و فهرست کارهایت را با قالب‌های آماده بنویس. '
                  'نگه داشتن انگشت روی کارت: سنجاق، تکثیر، انتقال، اتصال به درس، PDF. '
                  'یادداشت حذف‌شده ۳۰ روز در سطل می‌ماند.',
                  style: TextStyle(fontSize: 13, height: 1.6)),
            ),
          ),
        // جستجوی باریک
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 2, 16, 6),
          child: SizedBox(
            height: 42,
            child: TextField(
              controller: search,
              onChanged: (_) => _load(),
              style: const TextStyle(fontSize: 14),
              decoration: InputDecoration(
                isDense: true,
                contentPadding: EdgeInsets.zero,
                hintText: 'جستجو در یادداشت‌ها…',
                prefixIcon: const Icon(Icons.search, size: 20),
                suffixIcon: search.text.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: () {
                          search.clear();
                          _load();
                        }),
              ),
            ),
          ),
        ),
        // چیپ‌های حالت فیلتر
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              _mode('all', 'همه'),
              _mode('pinned', 'سنجاق', icon: Icons.push_pin_outlined),
              if (folders.isNotEmpty)
                _mode('folders', 'پوشه‌ها', icon: Icons.folder_outlined),
              if (tags.isNotEmpty) _mode('tags', 'برچسب‌ها', icon: Icons.tag),
              if (usedKinds.length > 1 || kindFilter != null)
                _mode('kinds', 'نوع', icon: Icons.category_outlined),
              _mode('trash', 'سطل', icon: Icons.delete_outline),
            ],
          ),
        ),
        // ردیف دوم: مقدارهای پوشه / برچسب / نوع
        if (mode == 'folders' || mode == 'tags' || mode == 'kinds')
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                if (mode == 'folders')
                  ...folders.map((f) =>
                      _chip(f, folder == f, () => folder = folder == f ? null : f)),
                if (mode == 'tags')
                  ...tags.map((t) =>
                      _chip('#$t', tag == t, () => tag = tag == t ? null : t)),
                if (mode == 'kinds')
                  ...usedKinds.map((k) => _chip(
                      k.key.isEmpty ? 'ساده' : k.label,
                      kindFilter == k.key,
                      () => kindFilter = kindFilter == k.key ? null : k.key,
                      icon: k.icon)),
              ],
            ),
          ),
        if (trash && list.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: Text('برای برگرداندن روی یادداشت بزن. بعد از ۳۰ روز خودکار پاک می‌شود.',
                style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
          ),
        Expanded(
          child: list.isEmpty
              ? Center(
                  child: Text(trash
                      ? 'سطل خالی است'
                      : 'یادداشتی نیست. اولی رو بنویس ✍️'))
              : grid
                  ? GridView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 2,
                              mainAxisSpacing: 10,
                              crossAxisSpacing: 10,
                              mainAxisExtent: 128),
                      itemCount: list.length,
                      itemBuilder: (_, i) => FadeSlideIn(
                          index: i < 8 ? i : 0, child: _card(list[i])),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
                      itemCount: list.length,
                      itemBuilder: (_, i) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: SizedBox(
                          height: 118,
                          child: FadeSlideIn(
                              index: i < 8 ? i : 0, child: _card(list[i])),
                        ),
                      ),
                    ),
        ),
      ]),
    );
  }

  /// چیپ حالت فیلتر (ردیف اول)
  Widget _mode(String m, String label, {IconData? icon}) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: ChoiceChip(
            visualDensity: VisualDensity.compact,
            avatar: icon == null ? null : Icon(icon, size: 15),
            label: Text(label, style: const TextStyle(fontSize: 12.5)),
            selected: mode == m,
            onSelected: (_) {
              final wasTrash = mode == 'trash';
              setState(() {
                mode = m;
                // فیلترهای ردیف دوم فقط در حالت خودشان می‌مانند
                if (m != 'folders') folder = null;
                if (m != 'tags') tag = null;
                if (m != 'kinds') kindFilter = null;
              });
              if (wasTrash || m == 'trash' || m == 'all') _load();
            }),
      );

  Widget _chip(String label, bool sel, VoidCallback set, {IconData? icon}) =>
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: FilterChip(
            visualDensity: VisualDensity.compact,
            avatar: icon == null ? null : Icon(icon, size: 15),
            label: Text(label, style: const TextStyle(fontSize: 12.5)),
            selected: sel,
            onSelected: (_) {
              setState(set);
              _load();
            }),
      );

  Widget _card(Note n) {
    final k = kindOf(kinds[n.id]);
    final course = n.courseId == null ? null : courseNames[n.courseId];
    final audio = audioCounts[n.id] ?? 0;
    final trash = mode == 'trash';
    return _NoteCard(
      note: n,
      kind: k,
      course: course,
      audioCount: audio,
      onTap: () => trash ? _trashActions(n) : _open(n),
      onLongPress: () => trash ? _trashActions(n) : _actions(n),
    );
  }
}

/// متن ساده برای اسنیپت کارت (بدون نشانه‌ها)
String _plain(String body) => body
    .split('\n')
    .where((l) => !l.trimLeft().startsWith('```') && l.trim() != '---')
    .map((l) => l
        .replaceFirst(RegExp(r'^#{1,3} '), '')
        .replaceFirst(RegExp(r'^> ?'), '')
        .replaceAll('**', '')
        .replaceAll('==', '')
        .trim())
    .where((l) => l.isNotEmpty && l != '•' && l != '☐')
    .take(4)
    .join(' · ');

/// کارت کوچک یادداشت: عنوان بولد، دو خط اسنیپت، پاورقی کوچک
class _NoteCard extends StatelessWidget {
  final Note note;
  final NoteKind kind;
  final String? course;
  final int audioCount;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  const _NoteCard(
      {required this.note,
      required this.kind,
      required this.course,
      required this.audioCount,
      required this.onTap,
      required this.onLongPress});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    // برچسب پاورقی: درس، وگرنه اولین برچسب، وگرنه پوشه، وگرنه نوع
    final label = course ??
        (note.tags.isNotEmpty
            ? '#${note.tags.first}'
            : note.folder.isNotEmpty
                ? note.folder
                : (kind.key.isEmpty ? 'یادداشت' : kind.label));
    final snippet = _plain(note.body);
    return Pressable(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Glass(
        tint: noteBg(context, note.color),
        radius: 18,
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(note.title.isEmpty ? 'بدون عنوان' : note.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 13.5, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Expanded(
              child: Text(snippet.isEmpty ? '—' : snippet,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 12, height: 1.55, color: cs.onSurfaceVariant)),
            ),
            Row(children: [
              Container(
                  width: 8,
                  height: 8,
                  decoration:
                      BoxDecoration(color: kind.color, shape: BoxShape.circle)),
              const SizedBox(width: 5),
              Flexible(
                child: Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 10.5, color: cs.primary)),
              ),
              if (audioCount > 0) ...[
                const SizedBox(width: 4),
                Icon(Icons.mic, size: 12, color: cs.primary),
              ],
              if (note.pinned) ...[
                const SizedBox(width: 4),
                const Icon(Icons.push_pin, size: 12),
              ],
              const Spacer(),
              Text(jalaliShort(note.updated),
                  style: TextStyle(fontSize: 10.5, color: cs.onSurfaceVariant)),
            ]),
          ],
        ),
      ),
    );
  }
}
