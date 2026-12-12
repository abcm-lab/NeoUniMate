import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../db/app_db.dart';
import '../models/models.dart';
import '../services/audio_notes.dart';
import '../services/backup.dart' show shareText;
import '../services/pdf_export.dart';
import '../utils/fa.dart';
import '../widgets/note_preview.dart';
import 'terms_screen.dart' show confirmDelete;

/// رنگ‌های یادداشت (اندیس ۰ = بی‌رنگ)
const noteColors = [
  null,
  Color(0xFFFFE8A3),
  Color(0xFFFFD6CC),
  Color(0xFFD4F0DC),
  Color(0xFFD6E4FF),
  Color(0xFFEBDDFF),
];
const noteColorsDark = [
  null,
  Color(0xFF4A3F1C),
  Color(0xFF4A2A24),
  Color(0xFF1F3D2A),
  Color(0xFF223252),
  Color(0xFF382A52),
];

Color? noteBg(BuildContext context, int i) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  if (i <= 0 || i >= noteColors.length) return null;
  return dark ? noteColorsDark[i] : noteColors[i];
}

/// نوع یادداشت (ستون kind در جدول notes)
class NoteKind {
  final String key; // '' = خالی
  final String label;
  final IconData icon;
  final Color color;
  const NoteKind(this.key, this.label, this.icon, this.color);
}

const noteKinds = [
  NoteKind('', 'یادداشت خالی', Icons.note_add_outlined, Color(0xFF64748B)),
  NoteKind('class', 'جزوه کلاس', Icons.school_outlined, Color(0xFF6366F1)),
  NoteKind('summary', 'خلاصه', Icons.auto_stories_outlined, Color(0xFF0EA5E9)),
  NoteKind('todo', 'لیست کارها', Icons.checklist, Color(0xFF10B981)),
  NoteKind('cornell', 'کرنل', Icons.view_quilt_outlined, Color(0xFFF59E0B)),
  NoteKind('exam', 'آمادگی امتحان', Icons.quiz_outlined, Color(0xFFEC4899)),
];

NoteKind kindOf(String? k) =>
    noteKinds.firstWhere((x) => x.key == (k ?? ''), orElse: () => noteKinds[0]);

/// متن آغازین هر قالب
String kindTemplate(String kind, {String topic = '', DateTime? date}) {
  switch (kind) {
    case 'class':
      return '## موضوع جلسه\n$topic\n'
          '${date != null ? 'تاریخ جلسه: ${jalaliLong(date)}\n' : ''}\n'
          '## نکات اصلی\n• \n\n## مثال‌ها\n• \n\n'
          '## سؤال‌هایی که باید بپرسم\n☐ \n\n## جمع‌بندی\n';
    case 'summary':
      return '## موضوع\n$topic\n\n## تعریف‌ها\n• \n\n'
          '## فرمول‌ها و نکته‌ها\n> \n\n## جمع‌بندی\n';
    case 'todo':
      return '☐ \n☐ \n☐ \n';
    case 'cornell':
      return '## پرسش‌ها و کلیدواژه‌ها\n• \n\n## یادداشت‌ها\n$topic\n• \n\n'
          '## خلاصه\n';
    case 'exam':
      return '## مباحث امتحان\n☐ \n☐ \n\n## منابع\n• \n\n'
          '## سؤال‌های مهم\n• \n\n## فرمول‌های حفظی\n> \n';
  }
  return '';
}

/// خواندن kind یادداشت‌ها با SQL خام
Future<Map<int, String>> noteKindsMap() async {
  final db = await AppDb.instance.db;
  final rows = await db.rawQuery('SELECT id, kind FROM notes');
  return {for (final r in rows) r['id'] as int: (r['kind'] as String?) ?? ''};
}

Future<void> setNoteKind(int id, String kind) async {
  final db = await AppDb.instance.db;
  await db.update('notes', {'kind': kind}, where: 'id = ?', whereArgs: [id]);
}

/// ویرایشگر یادداشت؛ ذخیره خودکار هنگام نوشتن و خروج
class NoteEditor extends StatefulWidget {
  final Note? note;
  final String? folder;
  final String? initialTitle, initialBody; // از قالب
  final String? kind; // نوع قالب؛ null = از پایگاه داده خوانده شود
  final int? courseId; // درس پیش‌فرض یادداشت تازه
  const NoteEditor(
      {super.key,
      this.note,
      this.folder,
      this.initialTitle,
      this.initialBody,
      this.kind,
      this.courseId});

  @override
  State<NoteEditor> createState() => _NoteEditorState();
}

class _NoteEditorState extends State<NoteEditor> {
  late final title =
      TextEditingController(text: widget.note?.title ?? widget.initialTitle);
  late final body =
      TextEditingController(text: widget.note?.body ?? widget.initialBody);
  final undo = UndoHistoryController();
  final bodyFocus = FocusNode();
  final findCtrl = TextEditingController();
  final _audioKey = GlobalKey<NoteAudioSectionState>();

  // اگر یادداشت از قبل متن دارد، با پیش‌نمایش باز شود
  late bool preview = (widget.note?.body ?? '').isNotEmpty;
  late String folder = widget.note?.folder ?? widget.folder ?? '';
  late List<String> tags = [...?widget.note?.tags];
  late int color = widget.note?.color ?? 0;
  late bool pinned = widget.note?.pinned ?? false;
  late int? courseId = widget.note?.courseId ?? widget.courseId;
  late int? id = widget.note?.id;
  late String kind = widget.kind ?? '';
  List<Course> courses = [];
  double fontSize = 16;
  bool finding = false;
  int _findAt = 0;
  bool saved = true;
  Timer? _autoSave;
  Future<void> _saveChain = Future.value();

  @override
  void initState() {
    super.initState();
    _init();
    title.addListener(_changed);
    body.addListener(_changed);
  }

  Future<void> _init() async {
    final db = AppDb.instance;
    final f = double.tryParse(await db.getSetting('note_font_size') ?? '');
    final t = await db.activeTerm();
    final c = t == null ? <Course>[] : await db.courses(t.id!);
    String? k;
    if (widget.kind == null && id != null) k = (await noteKindsMap())[id];
    if (!mounted) return;
    setState(() {
      if (f != null) fontSize = f;
      courses = c;
      if (k != null) kind = k;
    });
  }

  String _lastText = '';
  void _changed() {
    final now = '${title.text}\u0000${body.text}';
    if (now == _lastText) return; // فقط جابه‌جایی مکان‌نما
    _lastText = now;
    if (saved) setState(() => saved = false);
    _autoSave?.cancel();
    _autoSave = Timer(const Duration(milliseconds: 1500), _save);
  }

  // خالی = بدون متن، یا قالبی که هیچ تغییری نکرده
  bool get _empty =>
      (title.text.trim().isEmpty && body.text.trim().isEmpty) ||
      (id == null &&
          widget.initialBody != null &&
          widget.initialBody!.isNotEmpty &&
          body.text == widget.initialBody &&
          title.text == (widget.initialTitle ?? ''));

  /// ذخیره (پشت سر هم، تا دوبار درج نشود). force = حتی اگر خالی است
  Future<void> _save({bool force = false}) {
    _autoSave?.cancel();
    if (_empty && !force) return _saveChain;
    // گرفتن مقادیر همین حالا (بعد از dispose هم کار کند)
    final t = title.text.trim();
    final b = body.text;
    final snapshot = (
      folder: folder.trim(),
      tags: [...tags],
      color: color,
      pinned: pinned,
      courseId: courseId,
      kind: kind,
    );
    _saveChain = _saveChain.then((_) async {
      final newId = await AppDb.instance.saveNote(Note(
        id: id,
        title: t.isEmpty && b.trim().isEmpty ? 'یادداشت صوتی' : t,
        body: b,
        folder: snapshot.folder,
        tags: snapshot.tags,
        color: snapshot.color,
        pinned: snapshot.pinned,
        courseId: snapshot.courseId,
        updated: DateTime.now(),
      ));
      id = newId;
      await setNoteKind(newId, snapshot.kind);
      if (mounted) setState(() => saved = true);
    }).catchError((_) {});
    return _saveChain;
  }

  /// تغییر تنظیمی غیر متنی (رنگ، سنجاق، ...) + ذخیره خودکار
  void _set(VoidCallback f) {
    setState(f);
    if (id != null || !_empty) _save();
  }

  @override
  void dispose() {
    _save();
    title.removeListener(_changed);
    body.removeListener(_changed);
    title.dispose();
    body.dispose();
    undo.dispose();
    bodyFocus.dispose();
    findCtrl.dispose();
    super.dispose();
  }

  // ---------- ابزارهای قالب‌بندی ----------
  TextSelection get _sel {
    final s = body.selection;
    if (!s.isValid) return TextSelection.collapsed(offset: body.text.length);
    return s;
  }

  void _ensureEdit() {
    if (preview) setState(() => preview = false);
  }

  /// افزودن پیشوند به اول خط فعلی
  void _prefixLine(String prefix) {
    _ensureEdit();
    final t = body.text;
    final pos = _sel.baseOffset;
    final start = pos == 0 ? 0 : t.lastIndexOf('\n', pos - 1) + 1;
    body.value = TextEditingValue(
      text: t.substring(0, start) + prefix + t.substring(start),
      selection: TextSelection.collapsed(offset: pos + prefix.length),
    );
  }

  /// عنوان: # → ## → ### → بدون عنوان
  void _heading() {
    _ensureEdit();
    final t = body.text;
    final pos = _sel.baseOffset;
    final start = pos == 0 ? 0 : t.lastIndexOf('\n', pos - 1) + 1;
    var end = t.indexOf('\n', start);
    if (end < 0) end = t.length;
    var line = t.substring(start, end);
    final m = RegExp(r'^(#{1,3}) ').firstMatch(line);
    final old = m == null ? 0 : m.group(1)!.length;
    if (m != null) line = line.substring(m.end);
    final lvl = (old + 1) % 4;
    final next = lvl == 0 ? line : '${'#' * lvl} $line';
    final diff = next.length - (end - start);
    body.value = TextEditingValue(
      text: t.substring(0, start) + next + t.substring(end),
      selection: TextSelection.collapsed(
          offset: (pos + diff).clamp(start, start + next.length)),
    );
  }

  /// دور متن انتخاب‌شده نشانه می‌گذارد (پررنگ، کج، هایلایت)
  void _wrap(String mark) {
    _ensureEdit();
    final t = body.text;
    final s = _sel;
    final a = s.start, b = s.end;
    final inner = t.substring(a, b);
    body.value = TextEditingValue(
      text: t.substring(0, a) + mark + inner + mark + t.substring(b),
      selection: inner.isEmpty
          ? TextSelection.collapsed(offset: a + mark.length)
          : TextSelection(
              baseOffset: a + mark.length, extentOffset: b + mark.length),
    );
  }

  /// درج متن در مکان‌نما (در خط جدا اگر block باشد)
  void _insert(String s, {bool block = false, int? cursorBack}) {
    _ensureEdit();
    final t = body.text;
    final sel = _sel;
    var ins = s;
    if (block && sel.start > 0 && t[sel.start - 1] != '\n') ins = '\n$ins';
    final txt = t.substring(0, sel.start) + ins + t.substring(sel.end);
    final off = sel.start + ins.length - (cursorBack ?? 0);
    body.value = TextEditingValue(
        text: txt, selection: TextSelection.collapsed(offset: off));
    bodyFocus.requestFocus();
  }

  /// فهرست شماره‌دار: شماره بعد از خط قبلی
  void _numbered() {
    final t = body.text;
    final pos = _sel.baseOffset;
    final start = pos == 0 ? 0 : t.lastIndexOf('\n', pos - 1) + 1;
    var n = 1;
    if (start > 0) {
      final prevStart = start == 1 ? 0 : t.lastIndexOf('\n', start - 2) + 1;
      final prev = t.substring(prevStart, start - 1);
      final m = RegExp(r'^(\d+)[.)] ').firstMatch(prev);
      if (m != null) n = int.parse(m.group(1)!) + 1;
    }
    _prefixLine('$n. ');
  }

  /// ☐ ↔ ☑ در خط فعلی
  void _toggleCheck() {
    final t = body.text;
    final pos = _sel.baseOffset;
    final start = pos == 0 ? 0 : t.lastIndexOf('\n', pos - 1) + 1;
    if (start >= t.length) return;
    final ch = t[start];
    if (ch != '☐' && ch != '☑') {
      _prefixLine('☐ ');
      return;
    }
    final rep = ch == '☐' ? '☑' : '☐';
    body.value = TextEditingValue(
      text: t.substring(0, start) + rep + t.substring(start + 1),
      selection: TextSelection.collapsed(offset: pos),
    );
  }

  void _toggleLine(int i) {
    final ls = body.text.split('\n');
    if (i >= ls.length) return;
    ls[i] = ls[i].startsWith('☑')
        ? '☐${ls[i].substring(1)}'
        : '☑${ls[i].substring(1)}';
    body.text = ls.join('\n');
    setState(() {});
  }

  // ---------- جستجو در متن ----------
  int get _matchCount {
    final q = findCtrl.text;
    if (q.isEmpty) return 0;
    return q.allMatches(body.text).length;
  }

  void _findNext({bool back = false}) {
    final q = findCtrl.text;
    if (q.isEmpty) return;
    final t = body.text;
    final sel = body.selection;
    int i;
    if (back) {
      final from = (sel.isValid ? sel.start : t.length) - 1;
      i = from < 0 ? -1 : t.lastIndexOf(q, from);
      if (i < 0) i = t.lastIndexOf(q);
    } else {
      i = t.indexOf(q, _findAt.clamp(0, t.length));
      if (i < 0) i = t.indexOf(q);
    }
    if (i < 0) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('پیدا نشد')));
      return;
    }
    _findAt = i + q.length;
    setState(() => preview = false);
    body.selection = TextSelection(baseOffset: i, extentOffset: i + q.length);
    bodyFocus.requestFocus();
  }

  // ---------- دیالوگ‌ها ----------
  Future<String?> _ask(String label, [String initial = '']) {
    final c = TextEditingController(text: initial);
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(label),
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
  }

  Future<void> _fontSheet() async {
    await showModalBottomSheet(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text('اندازه متن: ${faNum(fontSize.round())}',
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              Slider(
                min: 12,
                max: 26,
                divisions: 14,
                value: fontSize,
                onChanged: (v) {
                  setS(() {});
                  setState(() => fontSize = v);
                },
              ),
            ]),
          ),
        ),
      ),
    );
    await AppDb.instance.setSetting('note_font_size', fontSize.toString());
  }

  Future<void> _pickColor() async {
    final r = await showModalBottomSheet<int>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Wrap(
            spacing: 12,
            runSpacing: 12,
            alignment: WrapAlignment.center,
            children: List.generate(noteColors.length, (i) {
              final c = noteBg(ctx, i) ?? Theme.of(ctx).colorScheme.surface;
              return GestureDetector(
                onTap: () => Navigator.pop(ctx, i),
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: c,
                    shape: BoxShape.circle,
                    border: Border.all(
                        width: color == i ? 3 : 1,
                        color: color == i
                            ? Theme.of(ctx).colorScheme.primary
                            : Colors.grey),
                  ),
                  child: i == 0 ? const Icon(Icons.format_color_reset) : null,
                ),
              );
            }),
          ),
        ),
      ),
    );
    if (r != null) _set(() => color = r);
  }

  Future<void> _pickKind() async {
    final r = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Padding(
            padding: EdgeInsets.all(12),
            child: Text('نوع یادداشت',
                style: TextStyle(fontWeight: FontWeight.w700)),
          ),
          for (final k in noteKinds)
            ListTile(
              leading: Icon(k.icon, color: k.color),
              title: Text(k.label),
              trailing: k.key == kind ? const Icon(Icons.check) : null,
              onTap: () => Navigator.pop(ctx, k.key),
            ),
        ]),
      ),
    );
    if (r != null) _set(() => kind = r);
  }

  String get _plain => '${title.text}\n\n${body.text}'.trim();

  void _snack(String s) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));

  Future<void> _menu(String v) async {
    switch (v) {
      case 'share':
        await shareText(_plain, subject: title.text);
      case 'pdf':
        try {
          await exportNotePdf(title.text, body.text);
        } catch (e) {
          _snack('ساخت PDF نشد: $e');
        }
      case 'copy':
        await Clipboard.setData(ClipboardData(text: _plain));
        if (mounted) _snack('کپی شد');
      case 'font':
        await _fontSheet();
      case 'color':
        await _pickColor();
      case 'kind':
        await _pickKind();
      case 'delete':
        if (id == null) return;
        if (await confirmDelete(context, 'یادداشت به سطل زباله برود؟')) {
          _autoSave?.cancel();
          // حذف = انتقال به سطل زباله (تا ۳۰ روز قابل برگشت)
          await AppDb.instance.trashNote(id!, true);
          id = null;
          title.clear();
          body.clear();
          if (mounted) Navigator.pop(context);
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final k = kindOf(kind);
    final words = body.text
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty && !RegExp(r'^[#>•☐☑\-*|=`]+$').hasMatch(w))
        .length;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        await _save();
        if (context.mounted) Navigator.pop(context);
      },
      child: Scaffold(
        backgroundColor: noteBg(context, color),
        appBar: AppBar(
          backgroundColor: noteBg(context, color),
          title: Text(k.label, style: const TextStyle(fontSize: 16)),
          actions: [
            IconButton(
              tooltip: preview ? 'ویرایش' : 'پیش‌نمایش',
              icon: Icon(
                  preview ? Icons.edit_outlined : Icons.visibility_outlined),
              onPressed: () => setState(() => preview = !preview),
            ),
            IconButton(
              tooltip: 'سنجاق',
              icon: Icon(pinned ? Icons.push_pin : Icons.push_pin_outlined),
              onPressed: () => _set(() => pinned = !pinned),
            ),
            IconButton(
              tooltip: 'ضبط صدا',
              icon: Icon(_audioKey.currentState?.recording == true
                  ? Icons.stop_circle_outlined
                  : Icons.mic_none),
              onPressed: () async {
                await _audioKey.currentState?.toggleRecord();
                if (mounted) setState(() {});
              },
            ),
            PopupMenuButton<String>(
              onSelected: _menu,
              itemBuilder: (_) => [
                _mi('kind', Icons.category_outlined, 'نوع یادداشت'),
                _mi('color', Icons.palette_outlined, 'رنگ یادداشت'),
                _mi('font', Icons.format_size, 'اندازه متن'),
                _mi('share', Icons.share_outlined, 'ارسال'),
                _mi('pdf', Icons.picture_as_pdf_outlined, 'خروجی PDF'),
                _mi('copy', Icons.copy_all_outlined, 'کپی متن'),
                if (id != null) _mi('delete', Icons.delete_outline, 'حذف'),
              ],
            ),
          ],
        ),
        body: Column(children: [
          if (finding)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 8, 4),
              child: Row(children: [
                Expanded(
                  child: TextField(
                    controller: findCtrl,
                    autofocus: true,
                    onChanged: (_) => setState(() => _findAt = 0),
                    onSubmitted: (_) => _findNext(),
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: 'جستجو در متن',
                      prefixIcon: const Icon(Icons.search),
                      suffixText: findCtrl.text.isEmpty
                          ? null
                          : '${faNum(_matchCount)} مورد',
                    ),
                  ),
                ),
                IconButton(
                    tooltip: 'قبلی',
                    icon: const Icon(Icons.keyboard_arrow_up),
                    onPressed: () => _findNext(back: true)),
                IconButton(
                    tooltip: 'بعدی',
                    icon: const Icon(Icons.keyboard_arrow_down),
                    onPressed: _findNext),
                IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => setState(() => finding = false)),
              ]),
            ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                TextField(
                  controller: title,
                  style: TextStyle(
                      fontSize: fontSize + 6, fontWeight: FontWeight.w700),
                  decoration: const InputDecoration(
                      hintText: 'عنوان',
                      filled: false,
                      border: InputBorder.none),
                ),
                _chips(context, k),
                NoteAudioSection(
                  key: _audioKey,
                  noteId: id,
                  ensureSaved: () async {
                    await _save(force: true);
                    return id;
                  },
                ),
                if (preview)
                  GestureDetector(
                    onDoubleTap: () => setState(() => preview = false),
                    child: Padding(
                      padding: const EdgeInsets.only(top: 12, bottom: 40),
                      child: NotePreview(
                        text: body.text,
                        fontSize: fontSize,
                        sectioned: kind.isNotEmpty && kind != 'todo',
                        bigChecks: kind == 'todo',
                        onToggleLine: _toggleLine,
                      ),
                    ),
                  )
                else
                  TextField(
                    controller: body,
                    focusNode: bodyFocus,
                    undoController: undo,
                    maxLines: null,
                    minLines: 12,
                    keyboardType: TextInputType.multiline,
                    style: TextStyle(fontSize: fontSize, height: 1.7),
                    decoration: const InputDecoration(
                        hintText: 'بنویس...',
                        filled: false,
                        border: InputBorder.none),
                  ),
              ],
            ),
          ),
          // شمارنده و وضعیت ذخیره
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(children: [
              Text('${faNum(words)} کلمه • ${faNum(body.text.length)} نویسه',
                  style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
              const Spacer(),
              Icon(saved ? Icons.cloud_done_outlined : Icons.sync,
                  size: 14, color: cs.onSurfaceVariant),
              const SizedBox(width: 4),
              Text(saved ? 'ذخیره شد' : 'در حال ذخیره…',
                  style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
            ]),
          ),
          _toolbar(context),
        ]),
      ),
    );
  }

  PopupMenuItem<String> _mi(String v, IconData i, String t) => PopupMenuItem(
      value: v,
      child: Row(
          children: [Icon(i, size: 20), const SizedBox(width: 12), Text(t)]));

  Widget _chips(BuildContext context, NoteKind k) {
    return Wrap(spacing: 6, runSpacing: 6, children: [
      ActionChip(
        avatar: Icon(k.icon, size: 18, color: k.color),
        label: Text(k.label),
        onPressed: _pickKind,
      ),
      ActionChip(
        avatar: const Icon(Icons.folder_outlined, size: 18),
        label: Text(folder.isEmpty ? 'پوشه' : folder),
        onPressed: () async {
          final r = await _ask('نام پوشه', folder);
          if (r != null) _set(() => folder = r);
        },
      ),
      ...tags.map((t) => InputChip(
            label: Text('#$t'),
            onDeleted: () => _set(() => tags.remove(t)),
          )),
      ActionChip(
        avatar: const Icon(Icons.tag, size: 18),
        label: const Text('برچسب'),
        onPressed: () async {
          final r = await _ask('برچسب جدید');
          if (r != null && r.isNotEmpty && !tags.contains(r)) {
            _set(() => tags.add(r.replaceAll(',', ' ')));
          }
        },
      ),
      if (courses.isNotEmpty)
        PopupMenuButton<int>(
          onSelected: (v) => _set(() => courseId = v == -1 ? null : v),
          itemBuilder: (_) => [
            const PopupMenuItem(value: -1, child: Text('بدون درس')),
            ...courses
                .map((c) => PopupMenuItem(value: c.id, child: Text(c.name))),
          ],
          child: Chip(
            avatar: const Icon(Icons.menu_book, size: 18),
            label: Text(courses
                    .where((c) => c.id == courseId)
                    .map((c) => c.name)
                    .firstOrNull ??
                'درس'),
          ),
        ),
    ]);
  }

  Widget _toolbar(BuildContext context) {
    Widget b(IconData i, String tip, VoidCallback? f) =>
        IconButton(tooltip: tip, icon: Icon(i, size: 22), onPressed: f);
    return SafeArea(
      top: false,
      child: SizedBox(
        height: 48,
        child: ValueListenableBuilder<UndoHistoryValue>(
          valueListenable: undo,
          builder: (_, u, __) => ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            children: [
              b(Icons.undo, 'برگرد', u.canUndo ? undo.undo : null),
              b(Icons.redo, 'دوباره', u.canRedo ? undo.redo : null),
              b(Icons.title, 'عنوان', _heading),
              b(Icons.format_bold, 'پررنگ', () => _wrap('**')),
              b(Icons.format_italic, 'کج', () => _wrap('*')),
              b(Icons.border_color_outlined, 'هایلایت', () => _wrap('==')),
              b(Icons.format_list_bulleted, 'فهرست', () => _prefixLine('• ')),
              b(Icons.format_list_numbered, 'فهرست شماره‌دار', _numbered),
              b(Icons.check_box_outlined, 'چک‌لیست', _toggleCheck),
              b(Icons.format_quote, 'نقل‌قول', () => _prefixLine('> ')),
              b(Icons.code, 'بلوک کد',
                  () => _insert('```\n\n```\n', block: true, cursorBack: 5)),
              b(Icons.horizontal_rule, 'خط جداکننده',
                  () => _insert('---\n', block: true)),
              b(
                  Icons.table_chart_outlined,
                  'جدول',
                  () => _insert('| ستون ۱ | ستون ۲ |\n|---|---|\n|  |  |\n',
                      block: true)),
              b(Icons.event_outlined, 'تاریخ و ساعت',
                  () => _insert(jalaliWithTime(DateTime.now()))),
              b(Icons.find_in_page_outlined, 'جستجو',
                  () => setState(() => finding = !finding)),
              b(Icons.format_size, 'اندازه متن', _fontSheet),
              b(Icons.palette_outlined, 'رنگ', _pickColor),
            ],
          ),
        ),
      ),
    );
  }
}
