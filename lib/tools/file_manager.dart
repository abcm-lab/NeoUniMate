// مدیر فایل: فایل‌های همه درس‌ها با فیلتر نوع دقیق، نوار حجم، مرتب‌سازی
// و «لینک به درس» (یک فایل در چند درس، بدون کپی دوباره)
import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../db/app_db.dart';
import '../models/models.dart' hide Clip;
import '../screens/course_files.dart';
import '../screens/terms_screen.dart' show confirmDelete;
import '../utils/fa.dart';
import '../widgets/glass.dart';

enum _Sort { date, name, size, type }

const _sortNames = {
  _Sort.date: 'تاریخ',
  _Sort.name: 'نام',
  _Sort.size: 'حجم',
  _Sort.type: 'نوع',
};

/// مدیر فایل: همه فایل‌های درس‌ها با پوشه‌بندی، جابه‌جایی، جستجو و مرتب‌سازی
class FileManagerScreen extends StatefulWidget {
  const FileManagerScreen({super.key});

  @override
  State<FileManagerScreen> createState() => _FileManagerScreenState();
}

class _FileManagerScreenState extends State<FileManagerScreen> {
  List<CourseFile> files = [];
  List<Course> courses = [];
  // پوشه‌های خالی ساخته‌شده (در تنظیمات): شناسه درس → نام پوشه‌ها
  Map<String, List<String>> savedFolders = {};

  int? courseId; // null = فهرست درس‌ها
  String folder = ''; // '' = ریشه درس
  String query = '';
  String kind = 'همه';
  _Sort sort = _Sort.date;
  bool grid = false;
  bool showInfo = false;
  bool busy = false;
  final selected = <int>{};
  final search = TextEditingController();

  // فیلتر نوع دقیق (نقطه ۱۰ ماکاپ)
  static const kinds = ['همه', 'PDF', 'Word', 'Excel', 'PPT', 'ZIP', 'عکس'];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final db = AppDb.instance;
    final f = await db.allFiles();
    final c = await db.allCourses();
    final raw = await db.getSetting('fm_folders');
    final g = await db.getSetting('fm_grid');
    final saved = <String, List<String>>{};
    try {
      final m = jsonDecode(raw ?? '{}') as Map<String, dynamic>;
      m.forEach((k, v) => saved[k] = List<String>.from(v as List));
    } catch (_) {}
    c.sort((a, b) => a.name.compareTo(b.name));
    if (!mounted) return;
    setState(() {
      files = f.map((e) => e.$1).toList();
      courses = c;
      savedFolders = saved;
      grid = g == '1';
      selected.removeWhere((id) => !files.any((x) => x.id == id));
      if (courseId != null && !courses.any((x) => x.id == courseId)) {
        courseId = null;
        folder = '';
      }
    });
  }

  Future<void> _saveFolders() =>
      AppDb.instance.setSetting('fm_folders', jsonEncode(savedFolders));

  void _msg(String t) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  Course? _course(int id) {
    for (final c in courses) {
      if (c.id == id) return c;
    }
    return null;
  }

  String _courseName(int id) => _course(id)?.name ?? 'درس حذف‌شده';

  /// پوشه‌های یک درس (از فایل‌ها + پوشه‌های خالی ذخیره‌شده)
  List<String> _foldersOf(int cid) {
    final s = <String>{
      ...files
          .where((f) => f.courseId == cid && f.folder.isNotEmpty)
          .map((f) => f.folder),
      ...?savedFolders['$cid'],
    }.toList()
      ..sort();
    return s;
  }

  /// نوع فایل از روی پسوند (برای فیلتر و نوار حجم)
  String _kindOf(CourseFile f) {
    final e = f.ext;
    if (e == 'pdf') return 'PDF';
    if (const ['doc', 'docx', 'odt', 'rtf'].contains(e)) return 'Word';
    if (const ['xls', 'xlsx', 'ods', 'csv'].contains(e)) return 'Excel';
    if (const ['ppt', 'pptx', 'odp'].contains(e)) return 'PPT';
    if (const ['zip', 'rar', '7z', 'tar', 'gz'].contains(e)) return 'ZIP';
    if (fileLook(e).$1 == Icons.image_outlined) return 'عکس';
    return 'سایر';
  }

  /// چند ردیف به یک فایل واقعی اشاره می‌کنند؟ (لینک‌شده به چند درس)
  int _refs(String path) => files.where((x) => x.path == path).length;

  /// حجم واقعی (هر فایل لینک‌شده یک بار حساب می‌شود)
  Map<String, int> get _sizeByKind {
    final seen = <String>{};
    final m = <String, int>{};
    for (final f in files) {
      if (!seen.add(f.path)) continue;
      final k = _kindOf(f);
      m[k] = (m[k] ?? 0) + f.size;
    }
    return m;
  }

  /// لینک فایل به درس دیگر: فقط یک ردیف تازه با همان مسیر؛ فایل کپی نمی‌شود
  Future<void> _linkToCourse(CourseFile f) async {
    final others = courses.where((c) => c.id != f.courseId).toList();
    if (others.isEmpty) return _msg('درس دیگری نیست.');
    final cid = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text('لینک به کدام درس؟ (بدون کپی؛ حجم اضافه نمی‌شود)',
                style: TextStyle(fontWeight: FontWeight.w700)),
          ),
          for (final c in others)
            ListTile(
              leading: CircleAvatar(radius: 8, backgroundColor: Color(c.color)),
              title: Text(c.name),
              enabled: !files.any((x) => x.path == f.path && x.courseId == c.id),
              onTap: () => Navigator.pop(ctx, c.id),
            ),
        ]),
      ),
    );
    if (cid == null) return;
    await AppDb.instance.addFile(CourseFile(
        courseId: cid,
        name: f.name,
        path: f.path,
        size: f.size,
        added: DateTime.now()));
    if (!mounted) return;
    _msg('به «${_courseName(cid)}» لینک شد.');
    _load();
  }

  /// فایل‌های قابل نمایش در جای فعلی (با جستجو: در همه جای محدوده)
  List<CourseFile> get _visible {
    final q = query.trim().toLowerCase();
    var l = files.where((f) {
      if (courseId != null && f.courseId != courseId) return false;
      if (q.isEmpty) {
        if (courseId == null) return false; // در ریشه فقط درس‌ها
        if (f.folder != folder) return false;
      } else if (!f.name.toLowerCase().contains(q) &&
          !_courseName(f.courseId).toLowerCase().contains(q) &&
          !f.folder.toLowerCase().contains(q)) {
        return false;
      }
      return kind == 'همه' || _kindOf(f) == kind;
    }).toList();
    // فیلتر نوع در ریشه بدون جستجو هم فایل‌ها را نشان بدهد
    if (courseId == null && q.isEmpty && kind != 'همه') {
      l = files.where((f) => _kindOf(f) == kind).toList();
    }
    int cmp(CourseFile a, CourseFile b) => switch (sort) {
          _Sort.name => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
          _Sort.size => b.size.compareTo(a.size),
          _Sort.type => a.ext.compareTo(b.ext) != 0
              ? a.ext.compareTo(b.ext)
              : a.name.compareTo(b.name),
          _Sort.date => b.added.compareTo(a.added),
        };
    return l..sort(cmp);
  }

  void _open(int? cid, [String f = '']) => setState(() {
        courseId = cid;
        folder = f;
        selected.clear();
      });

  // ---------- دیالوگ متن ----------
  Future<String?> _ask(String title,
      {String initial = '', String label = 'نام'}) async {
    final c = TextEditingController(text: initial);
    final r = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
            controller: c,
            autofocus: true,
            decoration: InputDecoration(labelText: label),
            onSubmitted: (v) => Navigator.pop(ctx, v)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('انصراف')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, c.text),
              child: const Text('تأیید')),
        ],
      ),
    );
    c.dispose();
    final t = r?.trim().replaceAll('/', '-');
    return (t == null || t.isEmpty) ? null : t;
  }

  // ---------- پوشه‌ها ----------
  Future<void> _newFolder() async {
    final cid = courseId;
    if (cid == null) return;
    final n = await _ask('پوشه تازه');
    if (n == null) return;
    if (_foldersOf(cid).contains(n)) return _msg('این پوشه از قبل هست.');
    savedFolders.putIfAbsent('$cid', () => []).add(n);
    await _saveFolders();
    _load();
  }

  Future<void> _renameFolder(String old) async {
    final cid = courseId!;
    final n = await _ask('تغییر نام پوشه', initial: old);
    if (n == null || n == old) return;
    for (final f in files.where((f) => f.courseId == cid && f.folder == old)) {
      await AppDb.instance.updateFile(f.copyWith(folder: n));
    }
    final l = savedFolders['$cid'] ?? [];
    l.remove(old);
    if (!l.contains(n)) l.add(n);
    savedFolders['$cid'] = l;
    await _saveFolders();
    _load();
  }

  Future<void> _deleteFolder(String name) async {
    final cid = courseId!;
    final inside = files.where((f) => f.courseId == cid && f.folder == name);
    if (!await confirmDelete(
        context,
        inside.isEmpty
            ? 'پوشه «$name» حذف شود؟'
            : 'پوشه «$name» حذف شود؟ ${faNum(inside.length)} فایل داخلش به ریشه درس منتقل می‌شود.')) {
      return;
    }
    for (final f in inside.toList()) {
      await AppDb.instance.updateFile(f.copyWith(folder: ''));
    }
    savedFolders['$cid']?.remove(name);
    await _saveFolders();
    _load();
  }

  // ---------- فایل‌ها ----------
  Future<void> _rename(CourseFile f) async {
    final n = await _ask('تغییر نام فایل', initial: f.name);
    if (n == null || n == f.name) return;
    // پسوند حفظ شود
    final ext = f.ext;
    final name =
        ext.isNotEmpty && !n.toLowerCase().endsWith('.$ext') ? '$n.$ext' : n;
    await AppDb.instance.updateFile(f.copyWith(name: name));
    _load();
  }

  Future<void> _deleteFiles(List<CourseFile> l) async {
    if (l.isEmpty) return;
    final ok = await confirmDelete(
        context,
        l.length == 1
            ? '«${l.first.name}» حذف شود؟'
            : '${faNum(l.length)} فایل حذف شود؟');
    if (!ok) return;
    for (final f in l) {
      await AppDb.instance.deleteFileRow(f.id!);
      // فایل واقعی فقط وقتی پاک می‌شود که لینک دیگری به آن نمانده باشد
      final stillUsed = (await AppDb.instance.allFiles())
          .any((x) => x.$1.path == f.path);
      if (!stillUsed) {
        try {
          await File(f.path).delete();
        } catch (_) {}
      }
    }
    selected.clear();
    _load();
  }

  Future<void> _share(List<CourseFile> l) async {
    if (l.isEmpty) return;
    if (l.length == 1) return shareFile(l.first);
    try {
      await Share.shareXFiles([for (final f in l) XFile(f.path, name: f.name)]);
    } catch (e) {
      _msg('اشتراک ممکن نشد: $e');
    }
  }

  /// جابه‌جایی به درس/پوشه دیگر
  Future<void> _move(List<CourseFile> l) async {
    if (l.isEmpty || courses.isEmpty) return;
    var cid = l.first.courseId;
    var fol = l.first.folder;
    final r = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setS) {
        final fols = _foldersOf(cid);
        if (fol.isNotEmpty && !fols.contains(fol)) fols.add(fol);
        return Padding(
          padding: EdgeInsets.fromLTRB(
              16, 0, 16, 16 + MediaQuery.of(ctx).viewInsets.bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                  l.length == 1
                      ? 'انتقال «${l.first.name}»'
                      : 'انتقال ${faNum(l.length)} فایل',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 17, fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                value: courses.any((c) => c.id == cid) ? cid : null,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'درس'),
                items: [
                  for (final c in courses)
                    DropdownMenuItem(
                        value: c.id,
                        child: Text(c.name, overflow: TextOverflow.ellipsis)),
                ],
                onChanged: (v) => setS(() {
                  cid = v ?? cid;
                  fol = '';
                }),
              ),
              const SizedBox(height: 12),
              const Text('پوشه'),
              const SizedBox(height: 6),
              Wrap(spacing: 6, runSpacing: 6, children: [
                ChoiceChip(
                    avatar: const Icon(Icons.home_outlined, size: 16),
                    label: const Text('ریشه درس'),
                    selected: fol.isEmpty,
                    onSelected: (_) => setS(() => fol = '')),
                for (final x in fols)
                  ChoiceChip(
                      avatar: const Icon(Icons.folder_outlined, size: 16),
                      label: Text(x),
                      selected: fol == x,
                      onSelected: (_) => setS(() => fol = x)),
                ActionChip(
                    avatar:
                        const Icon(Icons.create_new_folder_outlined, size: 16),
                    label: const Text('پوشه تازه'),
                    onPressed: () async {
                      final n = await _ask('پوشه تازه');
                      if (n != null) setS(() => fol = n);
                    }),
              ]),
              const SizedBox(height: 16),
              FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('انتقال')),
            ],
          ),
        );
      }),
    );
    if (r != true) return;
    for (final f in l) {
      await AppDb.instance.updateFile(f.copyWith(courseId: cid, folder: fol));
    }
    // پوشه تازه ذخیره شود تا اگر خالی شد هم بماند
    if (fol.isNotEmpty) {
      final s = savedFolders.putIfAbsent('$cid', () => []);
      if (!s.contains(fol)) {
        s.add(fol);
        await _saveFolders();
      }
    }
    selected.clear();
    _msg('منتقل شد به ${_courseName(cid)}${fol.isEmpty ? '' : ' › $fol'}');
    _load();
  }

  /// افزودن فایل: اگر درسی باز نیست اول درس انتخاب می‌شود
  Future<void> _addFiles() async {
    if (courses.isEmpty) return _msg('اول یک درس بساز.');
    var cid = courseId;
    if (cid == null) {
      cid = await showModalBottomSheet<int>(
        context: context,
        showDragHandle: true,
        builder: (ctx) => SafeArea(
          child: ListView(shrinkWrap: true, children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text('فایل‌ها به کدام درس اضافه شوند؟',
                  style: TextStyle(fontWeight: FontWeight.w700)),
            ),
            for (final c in courses)
              ListTile(
                leading:
                    CircleAvatar(radius: 8, backgroundColor: Color(c.color)),
                title: Text(c.name),
                onTap: () => Navigator.pop(ctx, c.id),
              ),
          ]),
        ),
      );
      if (cid == null) return;
    }
    FilePickerResult? r;
    try {
      r = await FilePicker.platform
          .pickFiles(allowMultiple: true, withReadStream: true);
    } catch (e) {
      _msg('انتخاب فایل باز نشد: $e');
      return;
    }
    if (r == null || r.files.isEmpty) return;
    setState(() => busy = true);
    var res = (0, 0);
    try {
      res = await importPicked(r.files, cid,
          folder: cid == courseId ? folder : '');
    } finally {
      if (mounted) setState(() => busy = false);
    }
    if (!mounted) return;
    _msg(res.$2 == 0
        ? '${faNum(res.$1)} فایل اضافه شد.'
        : '${faNum(res.$1)} فایل اضافه شد، ${faNum(res.$2)} ناموفق.');
    _load();
  }

  void _toggle(CourseFile f) => setState(() {
        if (!selected.remove(f.id)) selected.add(f.id!);
      });

  void _fileMenu(CourseFile f) {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
              title: Text(f.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(
                  '${_courseName(f.courseId)}${f.folder.isEmpty ? '' : ' › ${f.folder}'} · ${fileSize(f.size)} · ${jalaliShort(f.added)}')),
          for (final (icon, text, act) in [
            (Icons.visibility_outlined, 'باز کردن', () => _view(f)),
            (Icons.ios_share, 'اشتراک', () => shareFile(f)),
            (Icons.drive_file_rename_outline, 'تغییر نام', () => _rename(f)),
            (Icons.drive_file_move_outline, 'انتقال', () => _move([f])),
            (Icons.link, 'لینک به درس دیگر', () => _linkToCourse(f)),
            (Icons.check_box_outlined, 'انتخاب چندتایی', () => _toggle(f)),
            (Icons.delete_outline, 'حذف', () => _deleteFiles([f])),
          ])
            ListTile(
              leading: Icon(icon),
              title: Text(text),
              onTap: () {
                Navigator.pop(ctx);
                act();
              },
            ),
        ]),
      ),
    );
  }

  void _view(CourseFile f) => Navigator.push(
      context, MaterialPageRoute(builder: (_) => FileViewerScreen(file: f)));

  void _folderMenu(String name) {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
              leading: const Icon(Icons.drive_file_rename_outline),
              title: const Text('تغییر نام پوشه'),
              onTap: () {
                Navigator.pop(ctx);
                _renameFolder(name);
              }),
          ListTile(
              leading: const Icon(Icons.delete_outline),
              title: const Text('حذف پوشه'),
              onTap: () {
                Navigator.pop(ctx);
                _deleteFolder(name);
              }),
        ]),
      ),
    );
  }

  // ---------- ساخت رابط ----------
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final total = files.fold(0, (n, e) => n + e.size);
    final list = _visible;
    final searching = query.trim().isNotEmpty;
    final atRoot = courseId == null && !searching && kind == 'همه';
    final showFolders =
        courseId != null && folder.isEmpty && !searching && kind == 'همه';
    final folders = showFolders ? _foldersOf(courseId!) : <String>[];
    final selMode = selected.isNotEmpty;
    final selFiles = files.where((f) => selected.contains(f.id)).toList();

    return PopScope(
      canPop: courseId == null && !selMode,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (selMode) {
          setState(selected.clear);
        } else if (folder.isNotEmpty) {
          _open(courseId);
        } else {
          _open(null);
        }
      },
      child: Scaffold(
        appBar: selMode
            ? AppBar(
                leading: IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => setState(selected.clear)),
                title: Text('${faNum(selected.length)} انتخاب‌شده'),
                actions: [
                  IconButton(
                      tooltip: 'انتخاب همه',
                      icon: const Icon(Icons.select_all),
                      onPressed: () => setState(
                          () => selected.addAll(list.map((f) => f.id!)))),
                  IconButton(
                      tooltip: 'اشتراک',
                      icon: const Icon(Icons.ios_share),
                      onPressed: () => _share(selFiles)),
                  IconButton(
                      tooltip: 'انتقال',
                      icon: const Icon(Icons.drive_file_move_outline),
                      onPressed: () => _move(selFiles)),
                  IconButton(
                      tooltip: 'حذف',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => _deleteFiles(selFiles)),
                ],
              )
            : AppBar(title: const Text('مدیر فایل'), actions: [
                IconButton(
                    tooltip: 'راهنما',
                    onPressed: () => setState(() => showInfo = !showInfo),
                    icon: const Icon(Icons.info_outline)),
                PopupMenuButton<_Sort>(
                  tooltip: 'مرتب‌سازی',
                  icon: const Icon(Icons.sort),
                  initialValue: sort,
                  onSelected: (s) => setState(() => sort = s),
                  itemBuilder: (_) => [
                    for (final s in _Sort.values)
                      CheckedPopupMenuItem(
                          value: s,
                          checked: sort == s,
                          child: Text(_sortNames[s]!)),
                  ],
                ),
                IconButton(
                    tooltip: grid ? 'نمای فهرست' : 'نمای شبکه‌ای',
                    icon: Icon(grid
                        ? Icons.view_list_outlined
                        : Icons.grid_view_outlined),
                    onPressed: () {
                      setState(() => grid = !grid);
                      AppDb.instance.setSetting('fm_grid', grid ? '1' : '0');
                    }),
              ]),
        floatingActionButton: selMode
            ? null
            : Column(mainAxisSize: MainAxisSize.min, children: [
                if (courseId != null && folder.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: FloatingActionButton.small(
                        heroTag: 'fm_folder',
                        tooltip: 'پوشه تازه',
                        onPressed: _newFolder,
                        child: const Icon(Icons.create_new_folder_outlined)),
                  ),
                FloatingActionButton.extended(
                    heroTag: 'fm_add',
                    onPressed: busy ? null : _addFiles,
                    icon: busy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.upload_file),
                    label: const Text('افزودن فایل')),
              ]),
        body: RefreshIndicator(
          onRefresh: _load,
          child: CustomScrollView(slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              sliver: SliverList.list(children: [
                if (showInfo)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Glass(
                      tint: palette[1],
                      padding: const EdgeInsets.all(12),
                      child: const Text(
                          'فایل‌های همه درس‌ها اینجاست. درس را باز کن، پوشه بساز و فایل‌ها را جابه‌جا کن. '
                          'روی فایل بزن تا باز شود؛ نگه دار تا گزینه‌ها بیاید.',
                          style: TextStyle(fontSize: 13)),
                    ),
                  ),
                Glass(
                  child: Row(children: [
                    IconBadge(Icons.folder_copy_outlined, palette[5], size: 48),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${faNum(files.length)} فایل',
                                style: const TextStyle(
                                    fontSize: 18, fontWeight: FontWeight.w800)),
                            Text('فضای اشغال‌شده: ${fileSize(total)}',
                                style: const TextStyle(fontSize: 13)),
                          ]),
                    ),
                  ]),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: search,
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search),
                    hintText: courseId == null
                        ? 'جستجو در همه فایل‌ها'
                        : 'جستجو در این درس',
                    suffixIcon: query.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.close),
                            onPressed: () => setState(() {
                                  search.clear();
                                  query = '';
                                })),
                  ),
                  onChanged: (v) => setState(() => query = v),
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(children: [
                    for (final k in kinds)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 6),
                        child: ChoiceChip(
                          label: Text(k),
                          selected: kind == k,
                          onSelected: (_) => setState(() => kind = k),
                        ),
                      ),
                  ]),
                ),
                const SizedBox(height: 8),
                _breadcrumbs(cs),
                const SizedBox(height: 8),
              ]),
            ),
            if (atRoot) _coursesSliver(),
            if (folders.isNotEmpty) _foldersSliver(folders),
            if (!atRoot) _filesSliver(list, cs),
            if (!atRoot && list.isEmpty && folders.isEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(children: [
                    IconBadge(Icons.inbox_outlined, palette[7]),
                    const SizedBox(height: 10),
                    Text(
                        searching || kind != 'همه'
                            ? 'فایلی با این شرایط پیدا نشد.'
                            : 'اینجا خالی است. با «افزودن فایل» شروع کن.',
                        textAlign: TextAlign.center),
                  ]),
                ),
              ),
            const SliverToBoxAdapter(child: SizedBox(height: 120)),
          ]),
        ),
      ),
    );
  }

  Widget _breadcrumbs(ColorScheme cs) {
    Widget crumb(String t, VoidCallback? on, {IconData? icon}) => InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: on,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (icon != null) ...[
                Icon(icon, size: 16, color: on == null ? null : cs.primary),
                const SizedBox(width: 4),
              ],
              Text(t,
                  style: TextStyle(
                      fontWeight:
                          on == null ? FontWeight.w700 : FontWeight.w500,
                      color: on == null ? null : cs.primary)),
            ]),
          ),
        );
    const sep = Icon(Icons.chevron_left, size: 16);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      reverse: true,
      child: Row(children: [
        crumb('همه درس‌ها', courseId == null ? null : () => _open(null),
            icon: Icons.home_outlined),
        if (courseId != null) ...[
          sep,
          crumb(_courseName(courseId!),
              folder.isEmpty ? null : () => _open(courseId)),
        ],
        if (folder.isNotEmpty) ...[
          sep,
          crumb(folder, null, icon: Icons.folder_open_outlined),
        ],
      ]),
    );
  }

  SliverGridDelegate get _gridDelegate =>
      const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 180,
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: .95);

  /// درس‌ها به شکل پوشه
  Widget _coursesSliver() {
    if (courses.isEmpty) {
      return const SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Text('هنوز درسی نداری. اول از بخش درس‌ها یکی بساز.',
              textAlign: TextAlign.center),
        ),
      );
    }
    Widget item(Course c) {
      final l = files.where((f) => f.courseId == c.id);
      final size = l.fold(0, (n, f) => n + f.size);
      final sub = '${faNum(l.length)} فایل · ${fileSize(size)}';
      final col = Color(c.color);
      if (grid) {
        return Glass(
          tint: col,
          radius: 22,
          padding: const EdgeInsets.all(12),
          onTap: () => _open(c.id),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            IconBadge(Icons.folder, col, size: 42),
            const Spacer(),
            Text(c.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w700)),
            Text(sub, style: const TextStyle(fontSize: 11)),
          ]),
        );
      }
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Glass(
          radius: 20,
          padding: const EdgeInsets.all(10),
          onTap: () => _open(c.id),
          child: Row(children: [
            IconBadge(Icons.folder, col, size: 40),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(c.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    Text(sub, style: Theme.of(context).textTheme.bodySmall),
                  ]),
            ),
            const Icon(Icons.chevron_left),
          ]),
        ),
      );
    }

    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      sliver: grid
          ? SliverGrid.builder(
              gridDelegate: _gridDelegate,
              itemCount: courses.length,
              itemBuilder: (_, i) => item(courses[i]))
          : SliverList.builder(
              itemCount: courses.length,
              itemBuilder: (_, i) => item(courses[i])),
    );
  }

  /// پوشه‌های داخل درس
  Widget _foldersSliver(List<String> folders) {
    Widget item(String name) {
      final l = files
          .where((f) => f.courseId == courseId && f.folder == name)
          .toList();
      final sub = '${faNum(l.length)} فایل';
      final col = palette[6];
      if (grid) {
        return Glass(
          tint: col,
          radius: 22,
          padding: const EdgeInsets.all(12),
          onTap: () => _open(courseId, name),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              IconBadge(Icons.folder_outlined, col, size: 42),
              const Spacer(),
              IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.more_vert, size: 18),
                  onPressed: () => _folderMenu(name)),
            ]),
            const Spacer(),
            Text(name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w700)),
            Text(sub, style: const TextStyle(fontSize: 11)),
          ]),
        );
      }
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Glass(
          radius: 20,
          padding: const EdgeInsets.all(10),
          onTap: () => _open(courseId, name),
          child: Row(children: [
            IconBadge(Icons.folder_outlined, col, size: 40),
            const SizedBox(width: 10),
            Expanded(
                child: Text(name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600))),
            Text(sub, style: Theme.of(context).textTheme.bodySmall),
            IconButton(
                icon: const Icon(Icons.more_vert, size: 20),
                onPressed: () => _folderMenu(name)),
          ]),
        ),
      );
    }

    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      sliver: grid
          ? SliverGrid.builder(
              gridDelegate: _gridDelegate,
              itemCount: folders.length,
              itemBuilder: (_, i) => item(folders[i]))
          : SliverList.builder(
              itemCount: folders.length,
              itemBuilder: (_, i) => item(folders[i])),
    );
  }

  /// فایل‌ها
  Widget _filesSliver(List<CourseFile> list, ColorScheme cs) {
    final showPlace = courseId == null || query.trim().isNotEmpty;
    Widget item(CourseFile f) {
      final look = fileLook(f.ext);
      final sel = selected.contains(f.id);
      void tap() => selected.isNotEmpty ? _toggle(f) : _view(f);
      void hold() => selected.isNotEmpty ? _toggle(f) : _fileMenu(f);
      final place = showPlace
          ? '${_courseName(f.courseId)}${f.folder.isEmpty ? '' : ' › ${f.folder}'} · '
          : '';
      final badge = Stack(clipBehavior: Clip.none, children: [
        IconBadge(look.$1, look.$2, size: grid ? 44 : 40),
        if (sel)
          PositionedDirectional(
            end: -4,
            bottom: -4,
            child: CircleAvatar(
                radius: 10,
                backgroundColor: cs.primary,
                child: Icon(Icons.check, size: 14, color: cs.onPrimary)),
          ),
      ]);
      final card = grid
          ? Glass(
              radius: 22,
              tint: sel ? cs.primary : null,
              padding: const EdgeInsets.all(12),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    badge,
                    const Spacer(),
                    Text(f.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w600)),
                    Text('$place${fileSize(f.size)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11)),
                  ]),
            )
          : Glass(
              radius: 18,
              tint: sel ? cs.primary : null,
              padding: const EdgeInsets.all(10),
              child: Row(children: [
                badge,
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(f.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style:
                                const TextStyle(fontWeight: FontWeight.w600)),
                        Text(
                            '$place${fileSize(f.size)} · ${jalaliShort(f.added)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall),
                      ]),
                ),
                if (selected.isEmpty)
                  IconButton(
                      icon: const Icon(Icons.more_vert, size: 20),
                      onPressed: () => _fileMenu(f)),
              ]),
            );
      return GestureDetector(onTap: tap, onLongPress: hold, child: card);
    }

    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      sliver: grid
          ? SliverGrid.builder(
              gridDelegate: _gridDelegate,
              itemCount: list.length,
              itemBuilder: (_, i) => item(list[i]))
          : SliverList.builder(
              itemCount: list.length,
              itemBuilder: (_, i) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: item(list[i]))),
    );
  }
}
