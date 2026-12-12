// صفحه «کدنویسی»: محیط کد تمام‌صفحه، درسنامه و ابزارهای برنامه‌نویسی (همه آفلاین)
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart' show getDatabasesPath;
import 'package:webview_flutter/webview_flutter.dart';

import '../db/app_db.dart';
import '../models/models.dart';
import '../utils/fa.dart';
import '../widgets/glass.dart';
import 'code_editor.dart' show CodeController, CodeEditorScreen;
import 'coding_ref.dart';
import 'dev_tools.dart' show copyText, OutRow;

// ======================= ابزارهای مشترک =======================

/// کارت توضیح کوتاه بالای هر ابزار
class _Info extends StatelessWidget {
  final String text;
  const _Info(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Glass(
          padding: const EdgeInsets.all(12),
          tint: palette[1],
          child: Row(children: [
            Icon(Icons.info_outline, size: 18, color: palette[1]),
            const SizedBox(width: 8),
            Expanded(
                child: Text(text,
                    style: Theme.of(context).textTheme.bodySmall)),
          ]),
        ),
      );
}

/// فیلد کد: چپ‌به‌راست با فونت هم‌عرض
class _CodeField extends StatelessWidget {
  final TextEditingController c;
  final String label;
  final int minLines;
  final ValueChanged<String>? onChanged;
  const _CodeField(this.c, this.label, {this.minLines = 4, this.onChanged});

  @override
  Widget build(BuildContext context) => TextField(
        controller: c,
        onChanged: onChanged,
        minLines: minLines,
        maxLines: minLines + 8,
        textDirection: TextDirection.ltr,
        keyboardType: TextInputType.multiline,
        autocorrect: false,
        enableSuggestions: false,
        style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
        decoration: InputDecoration(
          labelText: label,
          alignLabelWithHint: true,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
        ),
      );
}

// ======================= صفحه اصلی کدنویسی =======================
// سه بخش: «محیط کد» تمام‌صفحه (درخت فایل، تب‌ها، ادیتور رنگی، خروجی، وضعیت)،
// «درسنامه» جدا با فصل‌ها و پرش به تمرین، و «ابزارها» (ابزارهای قبلی).

class _HubItem {
  final IconData icon;
  final String title;
  final String desc;
  final WidgetBuilder page;
  const _HubItem(this.icon, this.title, this.desc, this.page);
}

class CodingHubScreen extends StatefulWidget {
  /// ۰ = محیط کد، ۱ = درسنامه، ۲ = ابزارها
  final int initialTab;
  const CodingHubScreen({super.key, this.initialTab = 0});

  @override
  State<CodingHubScreen> createState() => _CodingHubScreenState();
}

class _CodingHubScreenState extends State<CodingHubScreen> {
  late int _tab = widget.initialTab.clamp(0, 2);
  final _env = GlobalKey<_CodeEnvState>();

  static final _items = <_HubItem>[
    _HubItem(Icons.code, 'قطعه‌کدها', 'نوشتن و ذخیره قطعه‌کد',
        (_) => const CodeEditorScreen()),
    _HubItem(Icons.web, 'پیش‌نمایش HTML', 'HTML/CSS/JS را اجرا ببین',
        (_) => const HtmlPreviewScreen()),
    _HubItem(Icons.data_object, 'JSON', 'مرتب، فشرده و درختی',
        (_) => const JsonToolScreen()),
    _HubItem(Icons.password, 'Regex و رمز عبور', 'تست الگو و ساخت رمز',
        (_) => const RegexPassScreen()),
    _HubItem(Icons.transform, 'کدگذاری', 'Base64، URL، Hex، UUID، زمان',
        (_) => const EncodeToolScreen()),
    _HubItem(Icons.menu_book, 'مرجع سریع', 'نحو زبان‌ها با مثال',
        (_) => const QuickRefScreen()),
  ];

  /// باز کردن تمرین یک فصل در محیط کد
  Future<void> _openExercise(LessonChapter c) async {
    setState(() => _tab = 0);
    await _env.currentState?.openExercise(c);
  }

  Widget _tools() => GridView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _items.length,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.15),
        itemBuilder: (c, i) {
          final it = _items[i];
          return PastelTile(
            icon: it.icon,
            color: palette[i % palette.length],
            title: it.title,
            subtitle: it.desc,
            onTap: () => Navigator.push(c, MaterialPageRoute(builder: it.page)),
          );
        },
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('کدنویسی'),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(52),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              child: SizedBox(
                width: double.infinity,
                child: SegmentedButton<int>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(
                        value: 0,
                        icon: Icon(Icons.terminal, size: 18),
                        label: Text('محیط کد')),
                    ButtonSegment(
                        value: 1,
                        icon: Icon(Icons.menu_book, size: 18),
                        label: Text('درسنامه')),
                    ButtonSegment(
                        value: 2,
                        icon: Icon(Icons.handyman_outlined, size: 18),
                        label: Text('ابزارها')),
                  ],
                  selected: {_tab},
                  onSelectionChanged: (s) => setState(() => _tab = s.first),
                ),
              ),
            ),
          ),
        ),
        // محیط کد زنده می‌ماند تا تب‌ها و متن‌های باز با رفتن به درسنامه گم نشوند
        body: IndexedStack(index: _tab, children: [
          _CodeEnv(key: _env),
          _LessonBookView(onExercise: _openExercise),
          _tools(),
        ]),
      );
}

// ----------------------- محیط کد -----------------------

/// زبان رنگ‌بندی از روی پسوند فایل
String _langOf(String path) {
  final e = p.extension(path).toLowerCase();
  return switch (e) {
    '.py' => 'Python',
    '.js' || '.json' => 'JavaScript',
    '.html' || '.htm' => 'HTML',
    '.css' => 'CSS',
    '.sql' => 'SQL',
    '.dart' => 'Dart',
    '.java' => 'Java',
    '.c' || '.cpp' || '.h' || '.hpp' => 'C++',
    '.cs' => 'C#',
    _ => 'متن',
  };
}

/// یک فایل باز در تب‌ها
class _OpenFile {
  final String path;
  final CodeController ctl;
  bool dirty = false;
  _OpenFile(this.path, String text)
      : ctl = CodeController(text: text, lang: _langOf(path));
}

class _CodeEnv extends StatefulWidget {
  const _CodeEnv({super.key});

  @override
  State<_CodeEnv> createState() => _CodeEnvState();
}

class _CodeEnvState extends State<_CodeEnv> {
  Directory? _root; // پوشه پروژه‌ها در حافظه خود برنامه
  final List<_OpenFile> _open = [];
  int _cur = -1;
  bool _showTree = true;
  final Set<String> _expanded = {};
  String? _output; // متن پنل خروجی
  bool _outputOk = true;
  int _ln = 1, _col = 1;

  _OpenFile? get _file => _cur >= 0 && _cur < _open.length ? _open[_cur] : null;

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    // ذخیره خودکار تغییرات ذخیره‌نشده هنگام خروج
    for (final f in _open) {
      if (f.dirty) {
        try {
          File(f.path).writeAsStringSync(f.ctl.text);
        } catch (_) {}
      }
      f.ctl.dispose();
    }
    super.dispose();
  }

  Future<void> _init() async {
    final d = Directory(
        p.join(p.dirname(await getDatabasesPath()), 'code_projects'));
    if (!d.existsSync()) {
      d.createSync(recursive: true);
      // فایل نمونه برای شروع
      File(p.join(d.path, 'index.html')).writeAsStringSync(
          '<!DOCTYPE html>\n<html dir="rtl">\n<head>\n<meta charset="utf-8">\n'
          '<link rel="stylesheet" href="style.css">\n</head>\n<body>\n'
          '  <h1>سلام دنیا!</h1>\n  <button onclick="hi()">بزن</button>\n'
          '  <script>\n    function hi() { alert("سلام!"); }\n  </script>\n'
          '</body>\n</html>\n');
      File(p.join(d.path, 'style.css')).writeAsStringSync(
          'body {\n  font-family: sans-serif;\n  padding: 16px;\n}\n');
    }
    if (mounted) setState(() => _root = d);
  }

  // ---------- فایل‌ها ----------

  Future<void> _openPath(String path) async {
    final i = _open.indexWhere((f) => f.path == path);
    if (i >= 0) {
      setState(() => _cur = i);
      return;
    }
    String text;
    try {
      final f = File(path);
      if (await f.length() > 256 * 1024) {
        _snack('فایل بزرگ‌تر از ۲۵۶ کیلوبایت است');
        return;
      }
      text = await f.readAsString();
    } catch (_) {
      _snack('این فایل متنی نیست یا باز نشد');
      return;
    }
    final of = _OpenFile(path, text);
    of.ctl.addListener(() => _onEdit(of));
    setState(() {
      // روی گوشی کم‌حافظه حداکثر ۶ تب باز می‌ماند
      if (_open.length >= 6) _close(0);
      _open.add(of);
      _cur = _open.length - 1;
    });
  }

  void _onEdit(_OpenFile f) {
    final sel = f.ctl.selection;
    if (sel.isValid && identical(f, _file)) {
      final before = f.ctl.text.substring(0, sel.baseOffset.clamp(0, f.ctl.text.length));
      final ln = '\n'.allMatches(before).length + 1;
      final col = before.length - (before.lastIndexOf('\n') + 1) + 1;
      if (ln != _ln || col != _col) {
        setState(() {
          _ln = ln;
          _col = col;
        });
      }
    }
  }

  Future<void> _save([_OpenFile? f]) async {
    f ??= _file;
    if (f == null) return;
    try {
      await File(f.path).writeAsString(f.ctl.text);
      setState(() => f!.dirty = false);
    } catch (_) {
      _snack('ذخیره نشد');
    }
  }

  void _close(int i) {
    final f = _open[i];
    if (f.dirty) {
      try {
        File(f.path).writeAsStringSync(f.ctl.text);
      } catch (_) {}
    }
    f.ctl.dispose();
    _open.removeAt(i);
    if (_cur >= _open.length) _cur = _open.length - 1;
  }

  Future<String?> _ask(String title, [String initial = '']) async {
    final t = TextEditingController(text: initial);
    final r = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: TextField(
            controller: t,
            autofocus: true,
            textDirection: TextDirection.ltr,
            decoration: const InputDecoration(hintText: 'main.py')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c), child: const Text('انصراف')),
          FilledButton(
              onPressed: () => Navigator.pop(c, t.text.trim()),
              child: const Text('تأیید')),
        ],
      ),
    );
    t.dispose();
    if (r == null || r.isEmpty) return null;
    // فقط نام ساده؛ بدون / یا ..
    if (r.contains('/') || r.contains('\\') || r == '.' || r == '..') {
      _snack('نام نامعتبر است');
      return null;
    }
    return r;
  }

  Future<void> _newEntry({required bool folder, String? inDir}) async {
    final root = _root;
    if (root == null) return;
    final name = await _ask(folder ? 'پوشه جدید' : 'فایل جدید');
    if (name == null) return;
    final path = p.join(inDir ?? root.path, name);
    if (FileSystemEntity.typeSync(path) != FileSystemEntityType.notFound) {
      _snack('این نام وجود دارد');
      return;
    }
    if (folder) {
      Directory(path).createSync(recursive: true);
      _expanded.add(path);
      setState(() {});
    } else {
      File(path).writeAsStringSync('');
      if (inDir != null) _expanded.add(inDir);
      await _openPath(path);
    }
  }

  Future<void> _entryMenu(FileSystemEntity e) async {
    final isDir = e is Directory;
    final a = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (isDir)
            ListTile(
                leading: const Icon(Icons.note_add_outlined),
                title: const Text('فایل جدید در این پوشه'),
                onTap: () => Navigator.pop(c, 'file')),
          ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('تغییر نام'),
              onTap: () => Navigator.pop(c, 'rename')),
          ListTile(
              leading: const Icon(Icons.delete_outline),
              title: const Text('حذف'),
              onTap: () => Navigator.pop(c, 'delete')),
        ]),
      ),
    );
    if (a == 'file') {
      await _newEntry(folder: false, inDir: e.path);
    } else if (a == 'rename') {
      final n = await _ask('نام جدید', p.basename(e.path));
      if (n == null) return;
      final np = p.join(p.dirname(e.path), n);
      await e.rename(np);
      setState(() {
        for (var i = _open.length - 1; i >= 0; i--) {
          if (_open[i].path == e.path || p.isWithin(e.path, _open[i].path)) {
            _close(i);
          }
        }
      });
    } else if (a == 'delete') {
      if (!mounted) return;
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text('«${p.basename(e.path)}» حذف شود؟'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: const Text('انصراف')),
            FilledButton(
                onPressed: () => Navigator.pop(c, true),
                child: const Text('حذف')),
          ],
        ),
      );
      if (ok != true) return;
      setState(() {
        for (var i = _open.length - 1; i >= 0; i--) {
          if (_open[i].path == e.path || p.isWithin(e.path, _open[i].path)) {
            _open[i].dirty = false; // دوباره نوشته نشود
            _close(i);
          }
        }
      });
      await e.delete(recursive: true);
      setState(() {});
    }
  }

  /// ساخت (در صورت نبود) و باز کردن فایل تمرین درسنامه
  Future<void> openExercise(LessonChapter c) async {
    final root = _root;
    if (root == null) return;
    final dir = Directory(p.join(root.path, 'تمرین‌ها'))
      ..createSync(recursive: true);
    final f = File(p.join(dir.path, c.file));
    if (!f.existsSync()) f.writeAsStringSync(c.starter);
    _expanded.add(dir.path);
    await _openPath(f.path);
    setState(() {
      _output = 'تمرین: ${c.exercise}';
      _outputOk = true;
    });
  }

  // ---------- اجرا / خروجی ----------

  Future<void> _run() async {
    final f = _file;
    if (f == null) return;
    await _save(f);
    final ext = p.extension(f.path).toLowerCase();
    final text = f.ctl.text;
    if (ext == '.html' || ext == '.htm') {
      if (!mounted) return;
      setState(() {
        _output = 'پیش‌نمایش ${p.basename(f.path)} باز شد (فایل‌های کنار آن مثل style.css هم خوانده می‌شوند).';
        _outputOk = true;
      });
      await Navigator.push(context,
          MaterialPageRoute(builder: (_) => _FilePreviewPage(path: f.path)));
    } else if (ext == '.json') {
      try {
        final v = jsonDecode(text);
        final pretty = const JsonEncoder.withIndent('  ').convert(v);
        setState(() {
          _output = 'JSON معتبر است ✓\n\n$pretty';
          _outputOk = true;
        });
      } on FormatException catch (e) {
        setState(() {
          _output = 'JSON نامعتبر: ${e.message}'
              '${e.offset != null ? ' (نویسه ${e.offset})' : ''}';
          _outputOk = false;
        });
      }
    } else if (ext == '.regex' || ext == '.re') {
      // خط اول = الگو، بقیه = متن آزمایش
      final i = text.indexOf('\n');
      final pat = i < 0 ? text : text.substring(0, i);
      final body = i < 0 ? '' : text.substring(i + 1);
      try {
        final ms = RegExp(pat, multiLine: true).allMatches(body).toList();
        final b = StringBuffer('${ms.length} تطابق\n');
        for (final m in ms.take(50)) {
          b.writeln('[${m.start}-${m.end}] ${m.group(0)}');
          for (var g = 1; g <= m.groupCount; g++) {
            b.writeln('   گروه $g: ${m.group(g)}');
          }
        }
        setState(() {
          _output = b.toString();
          _outputOk = true;
        });
      } catch (e) {
        setState(() {
          _output = 'الگوی نامعتبر: $e';
          _outputOk = false;
        });
      }
    } else {
      setState(() {
        _output = 'اجرای ${_langOf(f.path)} داخل برنامه ممکن نیست؛ فایل ذخیره شد.\n'
            'اجرا: HTML (پیش‌نمایش)، JSON (بررسی و مرتب‌سازی)، .regex (خط اول الگو، بقیه متن).';
        _outputOk = true;
      });
    }
  }

  void _snack(String t) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));
    }
  }

  // ---------- رابط ----------

  List<Widget> _treeOf(Directory d, int depth) {
    final cs = Theme.of(context).colorScheme;
    List<FileSystemEntity> items;
    try {
      items = d.listSync()
        ..sort((a, b) {
          final da = a is Directory ? 0 : 1, db = b is Directory ? 0 : 1;
          return da != db
              ? da - db
              : p.basename(a.path).toLowerCase().compareTo(p.basename(b.path).toLowerCase());
        });
    } catch (_) {
      return [];
    }
    final out = <Widget>[];
    for (final e in items) {
      final isDir = e is Directory;
      final open = _expanded.contains(e.path);
      final active = _file?.path == e.path;
      out.add(InkWell(
        onTap: () {
          if (isDir) {
            setState(() => open ? _expanded.remove(e.path) : _expanded.add(e.path));
          } else {
            _openPath(e.path);
          }
        },
        onLongPress: () => _entryMenu(e),
        child: Container(
          color: active ? cs.primary.withOpacity(.12) : null,
          padding: EdgeInsetsDirectional.only(
              start: 8 + depth * 14.0, top: 5, bottom: 5, end: 8),
          child: Row(children: [
            Icon(
                isDir
                    ? (open ? Icons.folder_open : Icons.folder_outlined)
                    : Icons.description_outlined,
                size: 16,
                color: isDir ? palette[6] : cs.onSurfaceVariant),
            const SizedBox(width: 6),
            Expanded(
              child: Text(p.basename(e.path),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13)),
            ),
            if (isDir)
              Icon(open ? Icons.expand_less : Icons.expand_more, size: 16),
          ]),
        ),
      ));
      if (isDir && open) out.addAll(_treeOf(e, depth + 1));
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final f = _file;
    final edBg = dark ? const Color(0xFF151823) : cs.surface;
    final root = _root;
    return Column(children: [
      // نوار ابزار
      Container(
        color: cs.surfaceContainerHighest.withOpacity(.6),
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Row(children: [
          IconButton(
              tooltip: 'درخت فایل',
              onPressed: () => setState(() => _showTree = !_showTree),
              icon: Icon(_showTree ? Icons.menu_open : Icons.account_tree_outlined)),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                for (var i = 0; i < _open.length; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
                    child: InputChip(
                      label: Text(
                          '${p.basename(_open[i].path)}${_open[i].dirty ? ' •' : ''}',
                          textDirection: TextDirection.ltr,
                          style: const TextStyle(fontSize: 12)),
                      selected: i == _cur,
                      showCheckmark: false,
                      visualDensity: VisualDensity.compact,
                      onPressed: () => setState(() => _cur = i),
                      onDeleted: () => setState(() => _close(i)),
                    ),
                  ),
              ]),
            ),
          ),
          IconButton(
              tooltip: 'فایل جدید',
              onPressed: () => _newEntry(folder: false),
              icon: const Icon(Icons.note_add_outlined)),
          IconButton(
              tooltip: 'پوشه جدید',
              onPressed: () => _newEntry(folder: true),
              icon: const Icon(Icons.create_new_folder_outlined)),
          IconButton(
              tooltip: 'ذخیره',
              onPressed: f == null ? null : () => _save(),
              icon: const Icon(Icons.save_outlined)),
          IconButton(
              tooltip: 'اجرا',
              onPressed: f == null ? null : _run,
              icon: Icon(Icons.play_arrow, color: palette[2])),
        ]),
      ),
      Expanded(
        child: Row(children: [
          if (_showTree)
            Container(
              width: 150,
              decoration: BoxDecoration(
                border: BorderDirectional(
                    end: BorderSide(color: cs.outlineVariant.withOpacity(.5))),
              ),
              child: root == null
                  ? const Center(child: CircularProgressIndicator())
                  : ListView(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(8, 2, 8, 6),
                          child: Text('پروژه‌ها',
                              style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: cs.onSurfaceVariant)),
                        ),
                        ..._treeOf(root, 0),
                        Padding(
                          padding: const EdgeInsets.all(8),
                          child: Text('نگه‌داشتن = تغییر نام / حذف',
                              style: TextStyle(
                                  fontSize: 10, color: cs.onSurfaceVariant)),
                        ),
                      ],
                    ),
            ),
          // ادیتور رنگی
          Expanded(
            child: Container(
              color: edBg,
              child: f == null
                  ? Center(
                      child: Text('یک فایل از درخت باز کن یا فایل جدید بساز',
                          style: TextStyle(color: cs.onSurfaceVariant)))
                  : Directionality(
                      textDirection: TextDirection.ltr,
                      child: TextField(
                        key: ValueKey(f.path),
                        controller: f.ctl,
                        expands: true,
                        maxLines: null,
                        minLines: null,
                        keyboardType: TextInputType.multiline,
                        autocorrect: false,
                        enableSuggestions: false,
                        textAlignVertical: TextAlignVertical.top,
                        style: const TextStyle(
                            fontFamily: 'monospace', fontSize: 13, height: 1.4),
                        decoration: const InputDecoration(
                          border: InputBorder.none,
                          filled: false,
                          contentPadding: EdgeInsets.all(10),
                        ),
                        onChanged: (_) {
                          if (!f.dirty) setState(() => f.dirty = true);
                        },
                      ),
                    ),
            ),
          ),
        ]),
      ),
      // پنل خروجی
      if (_output != null)
        Container(
          height: 150,
          width: double.infinity,
          color: dark ? const Color(0xFF0E1018) : const Color(0xFF1E2230),
          child: Column(children: [
            Row(children: [
              const SizedBox(width: 10),
              Icon(_outputOk ? Icons.terminal : Icons.error_outline,
                  size: 14, color: _outputOk ? Colors.white70 : Colors.redAccent),
              const SizedBox(width: 6),
              const Expanded(
                  child: Text('خروجی',
                      style: TextStyle(color: Colors.white70, fontSize: 12))),
              IconButton(
                  tooltip: 'کپی',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => copyText(context, _output!),
                  icon: const Icon(Icons.copy, size: 16, color: Colors.white70)),
              IconButton(
                  tooltip: 'بستن',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => setState(() => _output = null),
                  icon: const Icon(Icons.close, size: 16, color: Colors.white70)),
            ]),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
                child: SizedBox(
                  width: double.infinity,
                  child: SelectableText(_output!,
                      style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 12,
                          height: 1.4,
                          color: _outputOk
                              ? const Color(0xFFC3E88D)
                              : const Color(0xFFFF8A80))),
                ),
              ),
            ),
          ]),
        ),
      // نوار وضعیت
      Container(
        height: 26,
        color: cs.primary,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: DefaultTextStyle(
          style: TextStyle(color: cs.onPrimary, fontSize: 11),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Row(children: [
              Text(f == null ? '—' : _langOf(f.path)),
              const SizedBox(width: 14),
              if (f != null) Text('Ln $_ln, Col $_col'),
              const Spacer(),
              const Text('UTF-8'),
              const SizedBox(width: 14),
              Text(f == null ? 'آفلاین' : (f.dirty ? 'ذخیره‌نشده' : 'ذخیره شد ✓')),
            ]),
          ),
        ),
      ),
    ]);
  }
}

/// پیش‌نمایش یک فایل HTML از حافظه برنامه (فایل‌های کنار آن هم بار می‌شوند)
class _FilePreviewPage extends StatefulWidget {
  final String path;
  const _FilePreviewPage({required this.path});

  @override
  State<_FilePreviewPage> createState() => _FilePreviewPageState();
}

class _FilePreviewPageState extends State<_FilePreviewPage> {
  late final WebViewController _web = WebViewController()
    ..setJavaScriptMode(JavaScriptMode.unrestricted)
    ..setNavigationDelegate(NavigationDelegate(
      // صفحه‌های اینترنتی باز نمی‌شوند
      onNavigationRequest: (r) =>
          r.url.startsWith('http://') || r.url.startsWith('https://')
              ? NavigationDecision.prevent
              : NavigationDecision.navigate,
    ))
    ..loadFile(widget.path);

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(p.basename(widget.path)), actions: [
          IconButton(
              tooltip: 'اجرای دوباره',
              onPressed: () => _web.loadFile(widget.path),
              icon: const Icon(Icons.refresh)),
        ]),
        body: WebViewWidget(controller: _web),
      );
}

// ----------------------- درسنامه -----------------------

class _LessonBookView extends StatelessWidget {
  final ValueChanged<LessonChapter> onExercise;
  const _LessonBookView({required this.onExercise});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListView(padding: const EdgeInsets.all(16), children: [
      const _Info('درس‌های کوتاه برای مرور. «تمرین در محیط کد» فایل تمرین را می‌سازد و باز می‌کند. '
          'تمرین‌های HTML/JS را می‌شود همان‌جا اجرا کرد؛ پایتون و SQL فقط نوشته و ذخیره می‌شوند.'),
      for (var b = 0; b < lessonBooks.length; b++) ...[
        GlassHeader(lessonBooks[b].name),
        Padding(
          padding: const EdgeInsets.only(bottom: 8, right: 4, left: 4),
          child: Text(lessonBooks[b].desc,
              style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
        ),
        for (var i = 0; i < lessonBooks[b].chapters.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Glass(
              padding: EdgeInsets.zero,
              radius: 18,
              child: Theme(
                // حذف خط‌های پیش‌فرض ExpansionTile
                data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  leading: IconBadge(Icons.menu_book, palette[b % palette.length],
                      size: 34),
                  title: Text('فصل ${faNum(i + 1)} — ${lessonBooks[b].chapters[i].title}',
                      style: const TextStyle(
                          fontSize: 14, fontWeight: FontWeight.w700)),
                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                  expandedCrossAxisAlignment: CrossAxisAlignment.start,
                  children: _chapter(context, lessonBooks[b].chapters[i]),
                ),
              ),
            ),
          ),
      ],
    ]);
  }

  List<Widget> _chapter(BuildContext context, LessonChapter c) {
    final cs = Theme.of(context).colorScheme;
    return [
      for (final pt in c.points)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(
              padding: const EdgeInsets.only(top: 7),
              child: Icon(Icons.circle, size: 5, color: cs.primary),
            ),
            const SizedBox(width: 8),
            Expanded(
                child: Text(pt, style: const TextStyle(fontSize: 13, height: 1.6))),
          ]),
        ),
      const SizedBox(height: 4),
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: cs.surfaceContainerHighest.withOpacity(.6),
          borderRadius: BorderRadius.circular(12),
        ),
        child: SelectableText(c.example,
            textDirection: TextDirection.ltr,
            style: const TextStyle(fontFamily: 'monospace', fontSize: 12.5)),
      ),
      const SizedBox(height: 10),
      Text('تمرین: ${c.exercise}',
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, height: 1.6)),
      const SizedBox(height: 8),
      Align(
        alignment: AlignmentDirectional.centerEnd,
        child: FilledButton.tonalIcon(
          onPressed: () => onExercise(c),
          icon: const Icon(Icons.terminal, size: 18),
          label: const Text('تمرین در محیط کد'),
        ),
      ),
    ];
  }
}

// ======================= پیش‌نمایش HTML =======================

const _starterHtml = '<h1>سلام دنیا!</h1>\n<p id="msg">روی دکمه بزن.</p>\n'
    '<button onclick="hello()">کلیک</button>';
const _starterCss = 'body {\n  font-family: sans-serif;\n  direction: rtl;\n'
    '  padding: 16px;\n  background: #f5f7ff;\n}\nh1 { color: #6366f1; }\n'
    'button {\n  padding: 8px 16px;\n  border-radius: 12px;\n  border: none;\n'
    '  background: #10b981;\n  color: white;\n}';
const _starterJs = 'function hello() {\n'
    '  document.getElementById("msg").textContent = "کار کرد! 🎉";\n}';

/// ویرایش سه بخش HTML/CSS/JS و دیدن نتیجه در WebView
class HtmlPreviewScreen extends StatefulWidget {
  const HtmlPreviewScreen({super.key});

  @override
  State<HtmlPreviewScreen> createState() => _HtmlPreviewScreenState();
}

class _HtmlPreviewScreenState extends State<HtmlPreviewScreen> {
  final html = TextEditingController(text: _starterHtml);
  final css = TextEditingController(text: _starterCss);
  final js = TextEditingController(text: _starterJs);
  int? _id; // شناسه قطعه ذخیره‌شده (برای به‌روزرسانی)
  String _title = '';

  @override
  void dispose() {
    html.dispose();
    css.dispose();
    js.dispose();
    super.dispose();
  }

  // ساخت سند کامل از سه بخش
  String _doc() => '<!DOCTYPE html><html><head><meta charset="utf-8">'
      '<meta name="viewport" content="width=device-width, initial-scale=1">'
      '<style>${css.text}</style></head><body>${html.text}'
      '<script>${js.text}</script></body></html>';

  void _run() => Navigator.push(context,
      MaterialPageRoute(builder: (_) => _PreviewPage(html: _doc())));

  Future<void> _save() async {
    final t = TextEditingController(text: _title);
    final name = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('ذخیره قطعه'),
        content: TextField(
            controller: t,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'عنوان')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c), child: const Text('انصراف')),
          FilledButton(
              onPressed: () => Navigator.pop(c, t.text.trim()),
              child: const Text('ذخیره')),
        ],
      ),
    );
    t.dispose();
    if (name == null) return;
    final code =
        jsonEncode({'html': html.text, 'css': css.text, 'js': js.text});
    final id = await AppDb.instance.saveSnippet(Snippet(
        id: _id,
        title: name.isEmpty ? 'صفحه HTML' : name,
        lang: 'html',
        code: code,
        updated: DateTime.now()));
    _id ??= id;
    _title = name;
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('ذخیره شد')));
    }
  }

  Future<void> _load() async {
    final all =
        (await AppDb.instance.snippets()).where((s) => s.lang == 'html').toList();
    if (!mounted) return;
    if (all.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('قطعه HTML ذخیره‌شده‌ای نیست')));
      return;
    }
    final s = await showModalBottomSheet<Snippet>(
      context: context,
      builder: (c) => ListView.builder(
        shrinkWrap: true,
        itemCount: all.length,
        itemBuilder: (c, i) => ListTile(
          leading: const Icon(Icons.web),
          title: Text(all[i].title),
          subtitle: Text(jalaliWithTime(all[i].updated)),
          onTap: () => Navigator.pop(c, all[i]),
        ),
      ),
    );
    if (s == null) return;
    // کد به صورت JSON ذخیره شده؛ اگر نبود کل آن HTML است
    try {
      final m = jsonDecode(s.code) as Map<String, dynamic>;
      html.text = (m['html'] ?? '') as String;
      css.text = (m['css'] ?? '') as String;
      js.text = (m['js'] ?? '') as String;
    } catch (_) {
      html.text = s.code;
      css.text = '';
      js.text = '';
    }
    setState(() {
      _id = s.id;
      _title = s.title;
    });
  }

  void _reset() => setState(() {
        html.text = _starterHtml;
        css.text = _starterCss;
        js.text = _starterJs;
        _id = null;
        _title = '';
      });

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: Text(_title.isEmpty ? 'پیش‌نمایش HTML' : _title),
          actions: [
            IconButton(
                tooltip: 'باز کردن',
                onPressed: _load,
                icon: const Icon(Icons.folder_open)),
            IconButton(
                tooltip: 'ذخیره',
                onPressed: _save,
                icon: const Icon(Icons.save_outlined)),
            IconButton(
                tooltip: 'قالب اولیه',
                onPressed: _reset,
                icon: const Icon(Icons.restart_alt)),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
            onPressed: _run,
            icon: const Icon(Icons.play_arrow),
            label: const Text('اجرا')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
          children: [
            const _Info('کد را در سه بخش بنویسید و «اجرا» را بزنید. '
                'صفحه کاملاً آفلاین اجرا می‌شود و لینک‌های اینترنتی باز نمی‌شوند.'),
            _CodeField(html, 'HTML', minLines: 5),
            const SizedBox(height: 12),
            _CodeField(css, 'CSS', minLines: 5),
            const SizedBox(height: 12),
            _CodeField(js, 'JavaScript', minLines: 5),
          ],
        ),
      );
}

/// صفحه نمایش نتیجه در WebView (بدون اینترنت)
class _PreviewPage extends StatefulWidget {
  final String html;
  const _PreviewPage({required this.html});

  @override
  State<_PreviewPage> createState() => _PreviewPageState();
}

class _PreviewPageState extends State<_PreviewPage> {
  late final WebViewController _web = WebViewController()
    ..setJavaScriptMode(JavaScriptMode.unrestricted)
    ..setNavigationDelegate(NavigationDelegate(
      // جلوگیری از باز شدن صفحات اینترنتی
      onNavigationRequest: (r) =>
          r.url.startsWith('http://') || r.url.startsWith('https://')
              ? NavigationDecision.prevent
              : NavigationDecision.navigate,
    ))
    ..loadHtmlString(widget.html);

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('نتیجه'), actions: [
          IconButton(
              tooltip: 'اجرای دوباره',
              onPressed: () => _web.loadHtmlString(widget.html),
              icon: const Icon(Icons.refresh)),
        ]),
        body: WebViewWidget(controller: _web),
      );
}

// ======================= ابزار JSON =======================

/// مرتب‌سازی، فشرده‌سازی، اعتبارسنجی و نمای درختی JSON
class JsonToolScreen extends StatefulWidget {
  const JsonToolScreen({super.key});

  @override
  State<JsonToolScreen> createState() => _JsonToolScreenState();
}

class _JsonToolScreenState extends State<JsonToolScreen> {
  final input = TextEditingController(
      text: '{"name":"Ali","age":21,"skills":["dart","python"],'
          '"uni":{"city":"Tehran","gpa":17.5}}');
  String? _error;
  Object? _tree;
  bool _valid = false;

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  // تجزیه متن؛ در صورت خطا پیام فارسی می‌سازد
  Object? _parse() {
    try {
      final v = jsonDecode(input.text);
      setState(() {
        _error = null;
        _valid = true;
        _tree = v;
      });
      return v;
    } on FormatException catch (e) {
      final off = e.offset;
      var where = '';
      if (off != null && off <= input.text.length) {
        final before = input.text.substring(0, off);
        final line = '\n'.allMatches(before).length + 1;
        final col = off - (before.lastIndexOf('\n') + 1) + 1;
        where = ' (خط ${faNum(line)}، ستون ${faNum(col)})';
      }
      setState(() {
        _error = 'JSON نامعتبر$where:\n${e.message}';
        _valid = false;
        _tree = null;
      });
      return null;
    }
  }

  void _format() {
    final v = _parse();
    if (v != null) input.text = const JsonEncoder.withIndent('  ').convert(v);
  }

  void _minify() {
    final v = _parse();
    if (v != null) input.text = jsonEncode(v);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('JSON'), actions: [
          IconButton(
              tooltip: 'کپی',
              onPressed: () => copyText(context, input.text),
              icon: const Icon(Icons.copy)),
          IconButton(
              tooltip: 'پاک کردن',
              onPressed: () => setState(() {
                    input.clear();
                    _error = null;
                    _tree = null;
                    _valid = false;
                  }),
              icon: const Icon(Icons.clear_all)),
        ]),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const _Info('JSON را بچسبانید، سپس مرتب یا فشرده کنید. '
                'نمای درختی برای دیدن ساختار است؛ روی هر گره بزنید تا باز/بسته شود.'),
            _CodeField(input, 'JSON', minLines: 6),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: [
              FilledButton.icon(
                  onPressed: _format,
                  icon: const Icon(Icons.format_align_left),
                  label: const Text('مرتب')),
              FilledButton.tonalIcon(
                  onPressed: _minify,
                  icon: const Icon(Icons.compress),
                  label: const Text('فشرده')),
              OutlinedButton.icon(
                  onPressed: _parse,
                  icon: const Icon(Icons.rule),
                  label: const Text('بررسی')),
            ]),
            const SizedBox(height: 12),
            if (_error != null)
              Glass(
                tint: palette[8],
                padding: const EdgeInsets.all(12),
                child: Text(_error!, style: TextStyle(color: palette[8])),
              ),
            if (_valid)
              Glass(
                tint: palette[2],
                padding: const EdgeInsets.all(12),
                child: Row(children: [
                  Icon(Icons.check_circle, color: palette[2]),
                  const SizedBox(width: 8),
                  const Text('JSON معتبر است'),
                ]),
              ),
            if (_tree != null) ...[
              const GlassHeader('نمای درختی'),
              Glass(
                padding: const EdgeInsets.all(8),
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: _JsonNode(name: 'root', value: _tree, depth: 0),
                ),
              ),
            ],
          ],
        ),
      );
}

/// یک گره درخت JSON (شیء و آرایه قابل باز و بسته شدن)
class _JsonNode extends StatelessWidget {
  final String name;
  final Object? value;
  final int depth;
  const _JsonNode({required this.name, this.value, required this.depth});

  static const _mono = TextStyle(fontFamily: 'monospace', fontSize: 13);

  @override
  Widget build(BuildContext context) {
    final v = value;
    if (v is Map || v is List) {
      final entries = v is Map
          ? v.entries.map((e) => MapEntry(e.key.toString(), e.value)).toList()
          : [
              for (var i = 0; i < (v as List).length; i++)
                MapEntry('[$i]', v[i])
            ];
      final kind = v is Map ? '{${entries.length}}' : '[${entries.length}]';
      return ExpansionTile(
        dense: true,
        visualDensity: VisualDensity.compact,
        tilePadding: EdgeInsets.only(left: depth * 12.0, right: 4),
        initiallyExpanded: depth < 2,
        title: Text('$name  $kind',
            style: _mono.copyWith(
                fontWeight: FontWeight.w700, color: palette[5])),
        children: [
          // برای جلوگیری از کندی، حداکثر ۲۰۰ فرزند نمایش داده می‌شود
          for (final e in entries.take(200))
            _JsonNode(name: e.key, value: e.value, depth: depth + 1),
          if (entries.length > 200)
            Padding(
              padding: EdgeInsets.only(left: depth * 12.0 + 24),
              child: Text('… +${entries.length - 200}', style: _mono),
            ),
        ],
      );
    }
    final color = v is String
        ? palette[2]
        : v is num
            ? palette[3]
            : palette[4];
    final text = v is String ? '"$v"' : '$v';
    return Padding(
      padding: EdgeInsets.fromLTRB(depth * 12.0 + 16, 4, 4, 4),
      child: Text.rich(TextSpan(style: _mono, children: [
        TextSpan(text: '$name: '),
        TextSpan(text: text, style: TextStyle(color: color)),
      ])),
    );
  }
}

// ======================= Regex و رمز عبور =======================

class _Preset {
  final String name;
  final String pattern;
  final String desc;
  const _Preset(this.name, this.pattern, this.desc);
}

const _presets = [
  _Preset('ایمیل', r'[\w.+-]+@[\w-]+\.[\w.-]+',
      'نام کاربری (حروف، عدد، . + -)، سپس @، دامنه و پسوند مثل .com'),
  _Preset('موبایل ایران', r'(\+98|0098|0)?9\d{9}',
      'پیشوند اختیاری +98 یا 0، سپس ۹ و ۹ رقم دیگر. مثل 09121234567'),
  _Preset('URL', r'https?://[^\s/$.?#].[^\s]*',
      'شروع با http یا https و :// سپس هر چیزی تا فاصله'),
  _Preset(
      'IPv4',
      r'\b((25[0-5]|2[0-4]\d|1?\d?\d)\.){3}(25[0-5]|2[0-4]\d|1?\d?\d)\b',
      'چهار عدد ۰ تا ۲۵۵ که با نقطه جدا شده‌اند. مثل 192.168.1.1'),
  _Preset('تاریخ yyyy/mm/dd', r'\b\d{4}/(0[1-9]|1[0-2])/(0[1-9]|[12]\d|3[01])\b',
      'سال چهاررقمی، ماه ۰۱ تا ۱۲، روز ۰۱ تا ۳۱. مثل 1403/07/15'),
];

/// دو زبانه: تست Regex و ساخت رمز عبور
class RegexPassScreen extends StatelessWidget {
  const RegexPassScreen({super.key});

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 2,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Regex و رمز عبور'),
            bottom: const TabBar(tabs: [
              Tab(icon: Icon(Icons.manage_search), text: 'Regex'),
              Tab(icon: Icon(Icons.password), text: 'رمز عبور'),
            ]),
          ),
          body: const TabBarView(children: [_RegexTab(), _PassTab()]),
        ),
      );
}

class _RegexTab extends StatefulWidget {
  const _RegexTab();

  @override
  State<_RegexTab> createState() => _RegexTabState();
}

class _RegexTabState extends State<_RegexTab>
    with AutomaticKeepAliveClientMixin {
  final pattern = TextEditingController(text: r'\d+');
  final text = TextEditingController(
      text: 'شماره: 09121234567\nایمیل: ali@example.com\n'
          'سایت: https://example.org\nIP: 192.168.1.10\nتاریخ: 1403/07/15');
  bool _i = false, _m = true, _s = false, _u = true;
  String? _presetDesc;

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    pattern.dispose();
    text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    RegExp? re;
    String? err;
    List<RegExpMatch> matches = [];
    if (pattern.text.isNotEmpty) {
      try {
        re = RegExp(pattern.text,
            caseSensitive: !_i, multiLine: _m, dotAll: _s, unicode: _u);
        matches = re.allMatches(text.text).take(500).toList();
      } on FormatException catch (e) {
        err = e.message;
      }
    }
    final src = text.text;
    // ساخت متن با رنگ‌آمیزی تطابق‌ها
    final spans = <TextSpan>[];
    var last = 0;
    for (final m in matches) {
      if (m.end == m.start) continue; // تطابق خالی
      if (m.start < last) continue;
      spans.add(TextSpan(text: src.substring(last, m.start)));
      spans.add(TextSpan(
          text: src.substring(m.start, m.end),
          style: TextStyle(
              backgroundColor: palette[6].withOpacity(.35),
              fontWeight: FontWeight.w700)));
      last = m.end;
    }
    spans.add(TextSpan(text: src.substring(last)));

    return ListView(padding: const EdgeInsets.all(16), children: [
      const _Info('الگو را بنویسید؛ تطابق‌ها همزمان در متن رنگی می‌شوند. '
          'از الگوهای آماده هم می‌توانید استفاده کنید.'),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final p in _presets)
          ActionChip(
            label: Text(p.name),
            onPressed: () => setState(() {
              pattern.text = p.pattern;
              _presetDesc = '${p.name}: ${p.desc}';
            }),
          ),
      ]),
      if (_presetDesc != null) ...[
        const SizedBox(height: 8),
        Text(_presetDesc!, style: Theme.of(context).textTheme.bodySmall),
      ],
      const SizedBox(height: 12),
      TextField(
        controller: pattern,
        onChanged: (_) => setState(() => _presetDesc = null),
        textDirection: TextDirection.ltr,
        autocorrect: false,
        style: const TextStyle(fontFamily: 'monospace'),
        decoration: InputDecoration(
          labelText: 'الگو (Regex)',
          prefixText: '/ ',
          suffixText: ' /',
          errorText: err,
          errorMaxLines: 3,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
        ),
      ),
      const SizedBox(height: 8),
      Wrap(spacing: 8, children: [
        FilterChip(
            label: const Text('i بی‌توجه به بزرگی'),
            selected: _i,
            onSelected: (v) => setState(() => _i = v)),
        FilterChip(
            label: const Text('m چندخطی'),
            selected: _m,
            onSelected: (v) => setState(() => _m = v)),
        FilterChip(
            label: const Text('s نقطه=همه'),
            selected: _s,
            onSelected: (v) => setState(() => _s = v)),
        FilterChip(
            label: const Text('u یونیکد'),
            selected: _u,
            onSelected: (v) => setState(() => _u = v)),
      ]),
      const SizedBox(height: 12),
      _CodeField(text, 'متن آزمایشی',
          minLines: 4, onChanged: (_) => setState(() {})),
      const SizedBox(height: 12),
      Glass(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${faNum(matches.length)} تطابق',
              style: TextStyle(
                  fontWeight: FontWeight.w700, color: palette[0])),
          const SizedBox(height: 8),
          SelectableText.rich(TextSpan(
              style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 13,
                  color: Theme.of(context).colorScheme.onSurface),
              children: spans)),
        ]),
      ),
      if (matches.isNotEmpty) const GlassHeader('تطابق‌ها و گروه‌ها'),
      for (final (i, m) in matches.take(50).indexed)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Glass(
            padding: const EdgeInsets.all(10),
            onTap: () => copyText(context, m[0] ?? ''),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('#${faNum(i + 1)}  (${faNum(m.start)}–${faNum(m.end)})',
                      style: Theme.of(context).textTheme.bodySmall),
                  Text(m[0] ?? '',
                      textDirection: TextDirection.ltr,
                      style: const TextStyle(fontFamily: 'monospace')),
                  for (var g = 1; g <= m.groupCount; g++)
                    Text('گروه ${faNum(g)}: ${m[g] ?? '—'}',
                        style: TextStyle(fontSize: 12, color: palette[5])),
                ]),
          ),
        ),
    ]);
  }
}

// واژه‌های ساده برای ساخت عبارت عبور
const _words = [
  'apple', 'river', 'stone', 'cloud', 'tiger', 'piano', 'lemon', 'rocket',
  'forest', 'candle', 'silver', 'garden', 'planet', 'orange', 'window',
  'castle', 'dragon', 'pencil', 'coffee', 'mirror', 'shadow', 'winter',
  'summer', 'bridge', 'island', 'violet', 'thunder', 'meadow', 'falcon',
  'marble', 'pepper', 'cactus', 'harbor', 'jungle', 'lantern', 'magnet',
  'nectar', 'oyster', 'parrot', 'quartz', 'rabbit', 'saddle', 'tulip',
  'umbrella', 'velvet', 'walnut', 'yogurt', 'zebra', 'anchor', 'banjo',
  'cobalt', 'desert', 'ember', 'feather', 'glacier', 'hammer', 'igloo',
  'jacket', 'kettle', 'ladder', 'mango', 'noodle', 'orbit', 'pebble',
];

class _PassTab extends StatefulWidget {
  const _PassTab();

  @override
  State<_PassTab> createState() => _PassTabState();
}

class _PassTabState extends State<_PassTab>
    with AutomaticKeepAliveClientMixin {
  final _rnd = Random.secure(); // تولید تصادفی امن
  double _len = 16;
  double _wordCount = 5;
  bool _lower = true, _upper = true, _digits = true, _symbols = true;
  bool _noAmbig = true, _phrase = false;
  String _out = '';
  double _entropy = 0;

  static const _ambig = 'Il1O0o|`\'"';

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _gen();
  }

  void _gen() {
    if (_phrase) {
      final n = _wordCount.round();
      final w = List.generate(n, (_) => _words[_rnd.nextInt(_words.length)]);
      _out = w.join('-');
      _entropy = n * log(_words.length) / ln2;
    } else {
      var pool = '';
      if (_lower) pool += 'abcdefghijklmnopqrstuvwxyz';
      if (_upper) pool += 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
      if (_digits) pool += '0123456789';
      if (_symbols) pool += '!@#\$%^&*()-_=+[]{};:,.<>?/~|`\'"';
      if (_noAmbig) {
        pool = pool.split('').where((c) => !_ambig.contains(c)).join();
      }
      if (pool.isEmpty) {
        _out = '';
        _entropy = 0;
      } else {
        final n = _len.round();
        _out = List.generate(n, (_) => pool[_rnd.nextInt(pool.length)]).join();
        _entropy = n * log(pool.length) / ln2;
      }
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    // سطح قدرت بر اساس آنتروپی (بیت)
    final (label, color) = _entropy < 40
        ? ('ضعیف', palette[8])
        : _entropy < 60
            ? ('متوسط', palette[6])
            : _entropy < 80
                ? ('قوی', palette[2])
                : ('بسیار قوی', palette[0]);
    return ListView(padding: const EdgeInsets.all(16), children: [
      const _Info('گزینه‌ها را انتخاب و «ساخت» را بزنید. رمز با مولد تصادفی امن '
          'ساخته می‌شود؛ روی آن بزنید تا کپی شود.'),
      OutRow(_phrase ? 'عبارت عبور' : 'رمز عبور', _out, color: 5),
      Glass(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Text('قدرت: $label',
                style: TextStyle(fontWeight: FontWeight.w700, color: color)),
            const Spacer(),
            Text('${faNum(_entropy.toStringAsFixed(0))} بیت',
                style: Theme.of(context).textTheme.bodySmall),
          ]),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
                value: (_entropy / 128).clamp(0.0, 1.0),
                minHeight: 10,
                color: color,
                backgroundColor: color.withOpacity(.15)),
          ),
        ]),
      ),
      const SizedBox(height: 12),
      SwitchListTile(
          title: const Text('عبارت عبور (چند واژه)'),
          value: _phrase,
          onChanged: (v) {
            _phrase = v;
            _gen();
          }),
      if (_phrase) ...[
        Text('تعداد واژه: ${faNum(_wordCount.round())}'),
        Slider(
            value: _wordCount,
            min: 3,
            max: 10,
            divisions: 7,
            onChanged: (v) {
              _wordCount = v;
              _gen();
            }),
      ] else ...[
        Text('طول: ${faNum(_len.round())}'),
        Slider(
            value: _len,
            min: 4,
            max: 64,
            divisions: 60,
            onChanged: (v) {
              _len = v;
              _gen();
            }),
        CheckboxListTile(
            title: const Text('حروف کوچک a-z'),
            value: _lower,
            onChanged: (v) {
              _lower = v!;
              _gen();
            }),
        CheckboxListTile(
            title: const Text('حروف بزرگ A-Z'),
            value: _upper,
            onChanged: (v) {
              _upper = v!;
              _gen();
            }),
        CheckboxListTile(
            title: const Text('اعداد 0-9'),
            value: _digits,
            onChanged: (v) {
              _digits = v!;
              _gen();
            }),
        CheckboxListTile(
            title: const Text('نمادها !@#…'),
            value: _symbols,
            onChanged: (v) {
              _symbols = v!;
              _gen();
            }),
        CheckboxListTile(
            title: const Text('حذف نویسه‌های مشابه (l 1 I O 0)'),
            value: _noAmbig,
            onChanged: (v) {
              _noAmbig = v!;
              _gen();
            }),
      ],
      const SizedBox(height: 12),
      Row(children: [
        Expanded(
          child: FilledButton.icon(
              onPressed: _gen,
              icon: const Icon(Icons.refresh),
              label: const Text('ساخت')),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: OutlinedButton.icon(
              onPressed: _out.isEmpty ? null : () => copyText(context, _out),
              icon: const Icon(Icons.copy),
              label: const Text('کپی')),
        ),
      ]),
    ]);
  }
}

// ======================= کدگذاری =======================

enum _Codec { base64, url, html, unicode, hex }

const _codecNames = {
  _Codec.base64: 'Base64',
  _Codec.url: 'URL',
  _Codec.html: 'HTML',
  _Codec.unicode: r'\uXXXX',
  _Codec.hex: 'Hex',
};

/// کدگذاری/رمزگشایی متن، ساخت UUID و تبدیل زمان یونیکس
class EncodeToolScreen extends StatefulWidget {
  const EncodeToolScreen({super.key});

  @override
  State<EncodeToolScreen> createState() => _EncodeToolScreenState();
}

class _EncodeToolScreenState extends State<EncodeToolScreen> {
  final input = TextEditingController(text: 'سلام Hello <b>&</b>');
  final unix = TextEditingController();
  final dateIn = TextEditingController();
  _Codec _codec = _Codec.base64;
  String _out = '';
  String? _err;
  String _uuid = '';
  String _unixOut = '';
  String _dateOut = '';
  final _rnd = Random.secure();

  @override
  void initState() {
    super.initState();
    _uuid = _uuid4();
    _now();
  }

  @override
  void dispose() {
    input.dispose();
    unix.dispose();
    dateIn.dispose();
    super.dispose();
  }

  // ---------- کدگذاری ----------
  String _encode(String s) {
    switch (_codec) {
      case _Codec.base64:
        return base64.encode(utf8.encode(s));
      case _Codec.url:
        return Uri.encodeComponent(s);
      case _Codec.html:
        return const HtmlEscape().convert(s);
      case _Codec.unicode:
        final b = StringBuffer();
        for (final c in s.codeUnits) {
          b.write(c < 128
              ? String.fromCharCode(c)
              : '\\u${c.toRadixString(16).padLeft(4, '0')}');
        }
        return b.toString();
      case _Codec.hex:
        return utf8
            .encode(s)
            .map((b) => b.toRadixString(16).padLeft(2, '0'))
            .join(' ');
    }
  }

  String _decode(String s) {
    switch (_codec) {
      case _Codec.base64:
        return utf8.decode(base64.decode(base64.normalize(s.trim())));
      case _Codec.url:
        return Uri.decodeComponent(s);
      case _Codec.html:
        return s
            .replaceAll('&lt;', '<')
            .replaceAll('&gt;', '>')
            .replaceAll('&quot;', '"')
            .replaceAll('&#39;', "'")
            .replaceAll('&#x27;', "'")
            .replaceAll('&#x2F;', '/')
            .replaceAll('&amp;', '&');
      case _Codec.unicode:
        return s.replaceAllMapped(RegExp(r'\\u([0-9a-fA-F]{4})'),
            (m) => String.fromCharCode(int.parse(m[1]!, radix: 16)));
      case _Codec.hex:
        final clean = s.replaceAll(RegExp(r'[^0-9a-fA-F]'), '');
        if (clean.length.isOdd) throw const FormatException('تعداد رقم فرد');
        final bytes = [
          for (var i = 0; i < clean.length; i += 2)
            int.parse(clean.substring(i, i + 2), radix: 16)
        ];
        return utf8.decode(bytes);
    }
  }

  void _run(bool enc) {
    try {
      final r = enc ? _encode(input.text) : _decode(input.text);
      setState(() {
        _out = r;
        _err = null;
      });
    } catch (e) {
      setState(() {
        _out = '';
        _err = 'ورودی برای رمزگشایی معتبر نیست';
      });
    }
  }

  // ---------- UUID نسخه ۴ ----------
  String _uuid4() {
    final b = List<int>.generate(16, (_) => _rnd.nextInt(256));
    b[6] = (b[6] & 0x0f) | 0x40; // نسخه ۴
    b[8] = (b[8] & 0x3f) | 0x80; // واریانت
    final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-'
        '${h.substring(16, 20)}-${h.substring(20)}';
  }

  // ---------- زمان یونیکس ----------
  void _now() {
    final n = DateTime.now();
    unix.text = (n.millisecondsSinceEpoch ~/ 1000).toString();
    dateIn.text = n.toIso8601String().substring(0, 19).replaceFirst('T', ' ');
    _fromUnix();
    _fromDate();
  }

  void _fromUnix() {
    final v = int.tryParse(unix.text.trim());
    if (v == null) {
      setState(() => _unixOut = 'عدد معتبر وارد کنید');
      return;
    }
    // اگر ۱۳ رقمی بود یعنی میلی‌ثانیه است
    final ms = unix.text.trim().length >= 13 ? v : v * 1000;
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    setState(() => _unixOut = '${jalaliWithTime(d)}\n'
        '${d.toIso8601String().substring(0, 19).replaceFirst('T', ' ')} (میلادی، محلی)\n'
        '${d.toUtc().toIso8601String()}');
  }

  void _fromDate() {
    final d = DateTime.tryParse(dateIn.text.trim().replaceFirst(' ', 'T'));
    setState(() => _dateOut = d == null
        ? 'قالب: 2025-01-31 14:30:00'
        : '${d.millisecondsSinceEpoch ~/ 1000}');
  }

  Widget _ltrField(TextEditingController c, String label,
          ValueChanged<String> onChanged, {TextInputType? type}) =>
      TextField(
        controller: c,
        onChanged: onChanged,
        keyboardType: type,
        textDirection: TextDirection.ltr,
        style: const TextStyle(fontFamily: 'monospace'),
        decoration: InputDecoration(
          labelText: label,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('کدگذاری')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const _Info('نوع کدگذاری را انتخاب کنید و «کدگذاری» یا «رمزگشایی» را '
                'بزنید. پایین صفحه: ساخت UUID و تبدیل زمان یونیکس.'),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final c in _Codec.values)
                ChoiceChip(
                  label: Text(_codecNames[c]!),
                  selected: _codec == c,
                  onSelected: (_) => setState(() {
                    _codec = c;
                    _out = '';
                    _err = null;
                  }),
                ),
            ]),
            const SizedBox(height: 12),
            _CodeField(input, 'متن ورودی', minLines: 3),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: FilledButton.icon(
                    onPressed: () => _run(true),
                    icon: const Icon(Icons.lock_outline),
                    label: const Text('کدگذاری')),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.tonalIcon(
                    onPressed: () => _run(false),
                    icon: const Icon(Icons.lock_open),
                    label: const Text('رمزگشایی')),
              ),
            ]),
            const SizedBox(height: 12),
            if (_err != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(_err!, style: TextStyle(color: palette[8])),
              ),
            OutRow('خروجی (برای کپی بزنید)', _out),
            TextButton.icon(
                onPressed: _out.isEmpty
                    ? null
                    : () => setState(() {
                          input.text = _out;
                          _out = '';
                        }),
                icon: const Icon(Icons.swap_vert),
                label: const Text('خروجی ← ورودی')),
            const GlassHeader('UUID نسخه ۴'),
            OutRow('UUID', _uuid, color: 2),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: OutlinedButton.icon(
                  onPressed: () => setState(() => _uuid = _uuid4()),
                  icon: const Icon(Icons.autorenew),
                  label: const Text('UUID جدید')),
            ),
            GlassHeader('زمان یونیکس', action: 'اکنون', onAction: _now),
            _ltrField(unix, 'Unix timestamp (ثانیه یا میلی‌ثانیه)',
                (_) => _fromUnix(),
                type: TextInputType.number),
            const SizedBox(height: 10),
            OutRow('تاریخ', _unixOut, color: 3),
            _ltrField(dateIn, 'تاریخ میلادی yyyy-mm-dd hh:mm:ss',
                (_) => _fromDate()),
            const SizedBox(height: 10),
            OutRow('Unix (ثانیه)', _dateOut, color: 3),
          ],
        ),
      );
}

// ======================= مرجع سریع =======================

/// مرجع سریع نحو زبان‌ها با جستجو
class QuickRefScreen extends StatefulWidget {
  const QuickRefScreen({super.key});

  @override
  State<QuickRefScreen> createState() => _QuickRefScreenState();
}

class _QuickRefScreenState extends State<QuickRefScreen> {
  final search = TextEditingController();
  int _sec = 0;

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = search.text.trim().toLowerCase();
    // با جستجو، در همه بخش‌ها می‌گردیم
    final list = <(String, RefEntry)>[];
    if (q.isEmpty) {
      for (final e in codingRef[_sec].items) {
        list.add((codingRef[_sec].name, e));
      }
    } else {
      for (final s in codingRef) {
        for (final e in s.items) {
          if ('${e.title} ${e.syntax} ${e.desc} ${e.example}'
              .toLowerCase()
              .contains(q)) {
            list.add((s.name, e));
          }
        }
      }
    }
    return Scaffold(
      appBar: AppBar(title: const Text('مرجع سریع')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: TextField(
            controller: search,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'جستجو در همه زبان‌ها…',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: q.isEmpty
                  ? null
                  : IconButton(
                      onPressed: () => setState(search.clear),
                      icon: const Icon(Icons.close)),
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(20)),
            ),
          ),
        ),
        if (q.isEmpty)
          SizedBox(
            height: 48,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: codingRef.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (c, i) => ChoiceChip(
                label: Text(codingRef[i].name),
                selected: _sec == i,
                onSelected: (_) => setState(() => _sec = i),
              ),
            ),
          ),
        Expanded(
          child: list.isEmpty
              ? const Center(child: Text('موردی پیدا نشد'))
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  itemCount: list.length + (q.isEmpty ? 1 : 0),
                  itemBuilder: (c, i) {
                    if (q.isEmpty && i == 0) {
                      return const _Info('زبان را انتخاب کنید یا جستجو کنید. '
                          'روی هر کارت بزنید تا نحو آن کپی شود.');
                    }
                    final (sec, e) = list[q.isEmpty ? i - 1 : i];
                    return _RefCard(e, section: q.isEmpty ? null : sec);
                  },
                ),
        ),
      ]),
    );
  }
}

class _RefCard extends StatelessWidget {
  final RefEntry e;
  final String? section;
  const _RefCard(this.e, {this.section});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Glass(
        padding: const EdgeInsets.all(14),
        onTap: () => copyText(context, e.syntax),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
                child: Text(e.title,
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 15))),
            if (section != null)
              Text(section!,
                  style: TextStyle(fontSize: 11, color: palette[0])),
            const SizedBox(width: 6),
            Icon(Icons.copy, size: 16, color: palette[4]),
          ]),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: cs.primary.withOpacity(.07),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(e.syntax,
                textDirection: TextDirection.ltr,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 13)),
          ),
          const SizedBox(height: 6),
          Text(e.desc, style: TextStyle(color: cs.onSurfaceVariant)),
          if (e.example.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text('مثال:', style: Theme.of(context).textTheme.bodySmall),
            SizedBox(
              width: double.infinity,
              child: Text(e.example,
                  textDirection: TextDirection.ltr,
                  style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 12,
                      color: palette[2])),
            ),
          ],
        ]),
      ),
    );
  }
}
