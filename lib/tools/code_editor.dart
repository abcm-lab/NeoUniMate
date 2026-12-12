import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../db/app_db.dart';
import '../models/models.dart';
import '../services/backup.dart' show shareText;
import '../screens/terms_screen.dart' show confirmDelete;
import '../utils/fa.dart';
import '../widgets/anim.dart';

const codeLangs = [
  'Python',
  'C++',
  'C#',
  'Java',
  'Dart',
  'JavaScript',
  'HTML',
  'SQL',
  'متن'
];

/// فهرست قطعه‌کدها
class SnippetsScreen extends StatefulWidget {
  const SnippetsScreen({super.key});

  @override
  State<SnippetsScreen> createState() => _SnippetsScreenState();
}

class _SnippetsScreenState extends State<SnippetsScreen> {
  List<Snippet> list = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final l = await AppDb.instance.snippets();
    if (mounted) setState(() => list = l);
  }

  Future<void> _open([Snippet? s]) async {
    await Navigator.push(context,
        MaterialPageRoute(builder: (_) => CodeEditorScreen(snippet: s)));
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('کدنویس')),
      floatingActionButton: FloatingActionButton.extended(
          onPressed: _open,
          icon: const Icon(Icons.code),
          label: const Text('کد جدید')),
      body: list.isEmpty
          ? const Center(
              child: Text('کدهای تمرینی و نمونه‌های کلاس را اینجا نگه دار 💻'))
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
              children: stagger(list
                  .map((s) => Card(
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: cs.primaryContainer,
                            child: Text(
                                s.lang == 'متن' ? 'T' : s.lang.substring(0, 2),
                                style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: cs.onPrimaryContainer)),
                          ),
                          title: Text(s.title.isEmpty ? 'بدون عنوان' : s.title),
                          subtitle: Text(
                              '${s.lang} • ${faNum(s.code.split('\n').length)} خط • ${jalaliShort(s.updated)}'),
                          onTap: () => _open(s),
                        ),
                      ))
                  .toList()),
            ),
    );
  }
}

/// ویرایشگر کد با شماره خط و رنگ‌بندی ساده (اجرا ندارد)
class CodeEditorScreen extends StatefulWidget {
  final Snippet? snippet;
  const CodeEditorScreen({super.key, this.snippet});

  @override
  State<CodeEditorScreen> createState() => _CodeEditorScreenState();
}

class _CodeEditorScreenState extends State<CodeEditorScreen> {
  late final title = TextEditingController(text: widget.snippet?.title);
  late String lang = widget.snippet?.lang ?? 'Python';
  late final code =
      CodeController(text: widget.snippet?.code ?? '', lang: lang);
  late int? id = widget.snippet?.id;
  double fontSize = 14;

  @override
  void initState() {
    super.initState();
    _prev = code.text;
    code.addListener(() {
      if (code.text != _prev) _autoIndent();
      setState(() {}); // برای به‌روز شدن شماره خط‌ها
    });
  }

  Future<void> _save() async {
    if (code.text.trim().isEmpty && title.text.trim().isEmpty) return;
    id = await AppDb.instance.saveSnippet(Snippet(
        id: id,
        title: title.text.trim(),
        lang: lang,
        code: code.text,
        updated: DateTime.now()));
  }

  /// درج متن در محل نشانگر
  void _insert(String s, {int back = 0}) {
    final sel = code.selection;
    final t = code.text;
    final start = sel.start < 0 ? t.length : sel.start;
    final end = sel.end < 0 ? t.length : sel.end;
    code.value = TextEditingValue(
      text: t.replaceRange(start, end, s),
      selection: TextSelection.collapsed(offset: start + s.length - back),
    );
  }

  String _prev = '';

  /// اینتر هوشمند: بعد از زدن اینتر، تورفتگی خط قبل اضافه می‌شود
  void _autoIndent() {
    final t = code.text;
    final pos = code.selection.baseOffset;
    final justEnter = t.length == _prev.length + 1 &&
        pos > 0 &&
        pos <= t.length &&
        t[pos - 1] == '\n';
    _prev = t;
    if (!justEnter) return;
    final prevStart = t.lastIndexOf('\n', pos - 2) + 1;
    final line = t.substring(prevStart, pos - 1);
    var indent = RegExp(r'^[ \t]*').firstMatch(line)!.group(0)!;
    final tr = line.trimRight();
    if (tr.endsWith('{') || tr.endsWith(':') || tr.endsWith('(')) {
      indent += '    ';
    }
    if (indent.isEmpty) return;
    _prev = t.replaceRange(pos, pos, indent);
    code.value = TextEditingValue(
        text: _prev,
        selection: TextSelection.collapsed(offset: pos + indent.length));
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final lines = '\n'.allMatches(code.text).length + 1;
    final mono =
        TextStyle(fontFamily: 'monospace', fontSize: fontSize, height: 1.5);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        await _save();
        if (context.mounted) Navigator.pop(context);
      },
      child: Scaffold(
        appBar: AppBar(
          title: TextField(
            controller: title,
            decoration: const InputDecoration(
                hintText: 'عنوان کد', filled: false, border: InputBorder.none),
          ),
          actions: [
            PopupMenuButton<String>(
              tooltip: 'زبان',
              initialValue: lang,
              onSelected: (v) => setState(() {
                lang = v;
                code.lang = v;
              }),
              itemBuilder: (_) => codeLangs
                  .map((l) => PopupMenuItem(value: l, child: Text(l)))
                  .toList(),
              child: Chip(label: Text(lang)),
            ),
            IconButton(
              tooltip: 'ارسال',
              icon: const Icon(Icons.share_outlined),
              onPressed: () => shareText(code.text, subject: title.text),
            ),
            IconButton(
              tooltip: 'کپی',
              icon: const Icon(Icons.copy_all_outlined),
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: code.text));
                if (context.mounted) {
                  ScaffoldMessenger.of(context)
                      .showSnackBar(const SnackBar(content: Text('کد کپی شد')));
                }
              },
            ),
            PopupMenuButton<int>(
              onSelected: (v) async {
                if (v == 1) {
                  setState(() => fontSize = (fontSize + 2).clamp(10, 24));
                }
                if (v == 2) {
                  setState(() => fontSize = (fontSize - 2).clamp(10, 24));
                }
                if (v == 3 &&
                    id != null &&
                    await confirmDelete(context, 'این کد حذف شود؟')) {
                  await AppDb.instance.deleteSnippet(id!);
                  id = null;
                  code.clear();
                  title.clear();
                  if (context.mounted) Navigator.pop(context);
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 1, child: Text('بزرگ‌تر کردن متن')),
                PopupMenuItem(value: 2, child: Text('کوچک‌تر کردن متن')),
                PopupMenuItem(value: 3, child: Text('حذف')),
              ],
            ),
          ],
        ),
        body: Directionality(
          textDirection: TextDirection.ltr, // کد همیشه چپ‌به‌راست
          child: Column(children: [
            Expanded(
              child: Container(
                margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                decoration: BoxDecoration(
                  color: code.dark(context)
                      ? const Color(0xFF15171E)
                      : const Color(0xFFFAFAFC),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: cs.outlineVariant.withOpacity(.5)),
                ),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // شماره خط‌ها
                        Container(
                          width: 40,
                          padding: const EdgeInsets.only(right: 8),
                          child: Text(
                            List.generate(lines, (i) => '${i + 1}').join('\n'),
                            textAlign: TextAlign.right,
                            style: mono.copyWith(color: cs.outline),
                          ),
                        ),
                        Expanded(
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: IntrinsicWidth(
                              child: ConstrainedBox(
                                constraints: BoxConstraints(
                                    minWidth:
                                        MediaQuery.of(context).size.width - 90),
                                child: TextField(
                                  controller: code,
                                  maxLines: null,
                                  keyboardType: TextInputType.multiline,
                                  autocorrect: false,
                                  enableSuggestions: false,
                                  style: mono.copyWith(color: cs.onSurface),
                                  decoration: const InputDecoration(
                                      isCollapsed: true,
                                      filled: false,
                                      border: InputBorder.none,
                                      hintText: '// کد را اینجا بنویس'),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ]),
                ),
              ),
            ),
            // نوار کلیدهای کمکی برنامه‌نویسی
            SafeArea(
              top: false,
              child: SizedBox(
                height: 46,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  children: [
                    _key('⇥', () => _insert('    ')),
                    _key('{ }', () => _insert('{}', back: 1)),
                    _key('( )', () => _insert('()', back: 1)),
                    _key('[ ]', () => _insert('[]', back: 1)),
                    _key('" "', () => _insert('""', back: 1)),
                    _key(';', () => _insert(';')),
                    _key(':', () => _insert(':')),
                    _key('=', () => _insert(' = ')),
                    _key('<', () => _insert('<')),
                    _key('>', () => _insert('>')),
                    _key('#', () => _insert('#')),
                    _key('//', () => _insert('// ')),
                  ],
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _key(String label, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 4),
        child: Material(
          color: Theme.of(context).colorScheme.secondaryContainer,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Center(
                  child: Text(label,
                      style: const TextStyle(
                          fontFamily: 'monospace',
                          fontWeight: FontWeight.w700))),
            ),
          ),
        ),
      );
}

/// کنترلر متن با رنگ‌بندی کلمات کلیدی، رشته‌ها، اعداد و توضیحات
class CodeController extends TextEditingController {
  String lang;
  CodeController({super.text, required this.lang});

  bool dark(BuildContext c) => Theme.of(c).brightness == Brightness.dark;

  static const _kw = {
    'Python':
        'def class return if elif else for while in import from as try except finally with lambda None True False and or not pass break continue global yield print self',
    'C++':
        'int float double char bool void return if else for while do switch case break continue class struct public private protected include using namespace std new delete const auto true false cout cin endl string vector',
    'C#':
        'int float double char bool void return if else for foreach while do switch case break continue class struct public private protected static using namespace new const var true false string Console',
    'Java':
        'int float double char boolean void return if else for while do switch case break continue class interface public private protected static final new import package extends implements true false null String System',
    'Dart':
        'int double bool void return if else for while do switch case break continue class extends implements with final const var late required async await import true false null String List Map dynamic',
    'JavaScript':
        'function return if else for while do switch case break continue class const let var new import export from async await true false null undefined this console',
    'HTML':
        'html head body div span p a img script style link meta title ul li table tr td h1 h2 h3 class id href src',
    'CSS':
        'color background margin padding border display flex grid width height font size weight position absolute relative top left right bottom none block inline center justify content align items gap radius important',
    'SQL':
        'SELECT FROM WHERE INSERT INTO VALUES UPDATE SET DELETE CREATE TABLE PRIMARY KEY JOIN LEFT RIGHT ON AND OR NOT NULL ORDER BY GROUP COUNT AS',
  };

  @override
  TextSpan buildTextSpan(
      {required BuildContext context,
      TextStyle? style,
      required bool withComposing}) {
    final words = _kw[lang];
    if (words == null || text.isEmpty) {
      return TextSpan(text: text, style: style);
    }
    final d = dark(context);
    final kwC = d ? const Color(0xFFC792EA) : const Color(0xFF7C3AED);
    final strC = d ? const Color(0xFFC3E88D) : const Color(0xFF16A34A);
    final numC = d ? const Color(0xFFF78C6C) : const Color(0xFFEA580C);
    final comC = d ? const Color(0xFF7A8294) : const Color(0xFF94A3B8);
    final comment = (lang == 'Python')
        ? r'#.*'
        : (lang == 'SQL' ? r'--.*' : r'//.*|/\*[\s\S]*?\*/');
    final kw = words.split(' ').map(RegExp.escape).join('|');
    final re = RegExp(
        '($comment)|("(?:\\\\.|[^"\\\\])*"|\'(?:\\\\.|[^\'\\\\])*\')|\\b(\\d+\\.?\\d*)\\b|\\b($kw)\\b',
        caseSensitive: lang != 'SQL');
    final spans = <TextSpan>[];
    var last = 0;
    for (final m in re.allMatches(text)) {
      if (m.start > last) {
        spans.add(TextSpan(text: text.substring(last, m.start)));
      }
      final c = m.group(1) != null
          ? TextStyle(color: comC, fontStyle: FontStyle.italic)
          : m.group(2) != null
              ? TextStyle(color: strC)
              : m.group(3) != null
                  ? TextStyle(color: numC)
                  : TextStyle(color: kwC, fontWeight: FontWeight.w700);
      spans.add(TextSpan(text: m.group(0), style: c));
      last = m.end;
    }
    if (last < text.length) spans.add(TextSpan(text: text.substring(last)));
    return TextSpan(style: style, children: spans);
  }
}
