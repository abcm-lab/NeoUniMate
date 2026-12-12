import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';

import '../utils/fa.dart';
import '../widgets/glass.dart';
import 'base_converter.dart' show BaseConverterView;
import 'dev_tools.dart' show copyText, OutRow;

/// جعبه‌ابزار کامپیوتر: تبدیل مبنا، هش، رنگ و جدول درستی در یک صفحه
class ComputerToolsScreen extends StatelessWidget {
  const ComputerToolsScreen({super.key});

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 4,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('جعبه‌ابزار کامپیوتر'),
            bottom: const TabBar(isScrollable: true, tabs: [
              Tab(icon: Icon(Icons.numbers), text: 'تبدیل مبنا'),
              Tab(icon: Icon(Icons.fingerprint), text: 'هش'),
              Tab(icon: Icon(Icons.palette_outlined), text: 'رنگ'),
              Tab(icon: Icon(Icons.table_chart_outlined), text: 'جدول درستی'),
            ]),
          ),
          body: const TabBarView(children: [
            BaseConverterView(),
            _HashTab(),
            _ColorTab(),
            _TruthTab(),
          ]),
        ),
      );
}

/// کارت توضیح کوتاه بالای هر زبانه
Widget _info(String t, int color) => Glass(
      tint: palette[color],
      padding: const EdgeInsets.all(12),
      child: Text(t, style: const TextStyle(fontSize: 13)),
    );

// ======================= هش =======================
class _HashTab extends StatefulWidget {
  const _HashTab();

  @override
  State<_HashTab> createState() => _HashTabState();
}

class _HashTabState extends State<_HashTab> {
  final ctl = TextEditingController();
  final cmp = TextEditingController(); // هش مورد انتظار برای مقایسه

  @override
  void dispose() {
    ctl.dispose();
    cmp.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final b = utf8.encode(ctl.text);
    final has = ctl.text.isNotEmpty;
    final hashes = <String, String>{
      'MD5': has ? md5.convert(b).toString() : '',
      'SHA-1': has ? sha1.convert(b).toString() : '',
      'SHA-256': has ? sha256.convert(b).toString() : '',
      'SHA-512': has ? sha512.convert(b).toString() : '',
    };
    // مقایسه بدون حساسیت به حروف بزرگ/کوچک و فاصله
    final want = cmp.text.trim().toLowerCase().replaceAll(' ', '');
    String? match;
    if (has && want.isNotEmpty) {
      for (final e in hashes.entries) {
        if (e.value == want) match = e.key;
      }
    }
    return ListView(padding: const EdgeInsets.all(16), children: [
      _info(
          'متن را بنویس تا هش‌های MD5 و SHA ساخته شود. برای بررسی سلامت فایل یا رمز، هش مورد انتظار را در کادر مقایسه بگذار.',
          1),
      const SizedBox(height: 14),
      TextField(
        controller: ctl,
        minLines: 2,
        maxLines: 6,
        decoration: const InputDecoration(labelText: 'متن ورودی'),
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: 14),
      for (final (k, e) in hashes.entries.indexed)
        OutRow(e.key, e.value, color: k),
      const SizedBox(height: 4),
      Directionality(
        textDirection: TextDirection.ltr,
        child: TextField(
          controller: cmp,
          style: const TextStyle(fontFamily: 'monospace'),
          decoration: const InputDecoration(labelText: 'هش برای مقایسه'),
          onChanged: (_) => setState(() {}),
        ),
      ),
      if (has && want.isNotEmpty) ...[
        const SizedBox(height: 12),
        Glass(
          tint: match != null ? palette[2] : palette[8],
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            Icon(match != null ? Icons.check_circle : Icons.cancel,
                color: match != null ? palette[2] : palette[8]),
            const SizedBox(width: 10),
            Expanded(
                child: Text(match != null
                    ? 'یکسان است (الگوریتم $match)'
                    : 'با هیچ‌کدام از هش‌ها یکسان نیست')),
          ]),
        ),
      ],
      const SizedBox(height: 12),
      const Text('هش یک‌طرفه است و برگشت‌پذیر نیست. لمس هر کادر = کپی.',
          style: TextStyle(fontSize: 12)),
    ]);
  }
}

// ======================= رنگ =======================
class _ColorTab extends StatefulWidget {
  const _ColorTab();

  @override
  State<_ColorTab> createState() => _ColorTabState();
}

class _ColorTabState extends State<_ColorTab> {
  double r = 108, g = 99, b = 255;
  // HSL جدا نگه داشته می‌شود تا با گرد کردن، رنگ‌مایه نپرد
  double h = 0, s = 0, l = 0;
  final hex = TextEditingController();

  @override
  void initState() {
    super.initState();
    _syncHsl();
    hex.text = _hex;
  }

  @override
  void dispose() {
    hex.dispose();
    super.dispose();
  }

  Color get c => Color.fromARGB(255, r.round(), g.round(), b.round());
  String get _hex => '#${[
        r,
        g,
        b
      ].map((v) => v.round().toRadixString(16).padLeft(2, '0')).join().toUpperCase()}';

  void _syncHsl() {
    final x = HSLColor.fromColor(c);
    h = x.hue;
    s = x.saturation * 100;
    l = x.lightness * 100;
  }

  void _setRgb(Color x) {
    r = x.red.toDouble();
    g = x.green.toDouble();
    b = x.blue.toDouble();
  }

  void _fromHex(String v) {
    var t = v.trim().replaceAll('#', '');
    if (t.length == 3) t = t.split('').map((x) => '$x$x').join();
    if (t.length != 6) return;
    final n = int.tryParse(t, radix: 16);
    if (n == null) return;
    setState(() {
      r = ((n >> 16) & 255).toDouble();
      g = ((n >> 8) & 255).toDouble();
      b = (n & 255).toDouble();
      _syncHsl();
    });
  }

  Widget _slider(String n, double v, double max, Color col,
          void Function(double) f) =>
      Row(children: [
        SizedBox(width: 22, child: Text(n)),
        Expanded(
          child: Slider(
              value: v.clamp(0, max).toDouble(),
              max: max,
              activeColor: col,
              onChanged: (x) {
                setState(() => f(x));
                hex.text = _hex;
              }),
        ),
        SizedBox(width: 36, child: Text('${v.round()}')),
      ]);

  @override
  Widget build(BuildContext context) {
    final rgb = 'rgb(${r.round()}, ${g.round()}, ${b.round()})';
    final hslS = 'hsl(${h.round()}, ${s.round()}%, ${l.round()}%)';
    final flutter = 'Color(0xFF${_hex.substring(1)})';
    final light = c.computeLuminance() > .5;
    void hslChanged() => _setRgb(
        HSLColor.fromAHSL(1, h.clamp(0, 360).toDouble() % 360, s / 100, l / 100)
            .toColor());
    return ListView(padding: const EdgeInsets.all(16), children: [
      _info(
          'رنگ را با HEX یا لغزنده‌های RGB/HSL بساز؛ کدهای آماده برای CSS و Flutter را با لمس کپی کن.',
          5),
      const SizedBox(height: 14),
      Container(
        height: 120,
        alignment: Alignment.center,
        decoration: BoxDecoration(
            color: c,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                  color: c.withOpacity(.4),
                  blurRadius: 20,
                  offset: const Offset(0, 8))
            ]),
        child: Text(_hex,
            textDirection: TextDirection.ltr,
            style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: light ? Colors.black87 : Colors.white)),
      ),
      const SizedBox(height: 14),
      Directionality(
        textDirection: TextDirection.ltr,
        child: Column(children: [
          TextField(
            controller: hex,
            style: const TextStyle(fontFamily: 'monospace'),
            decoration: const InputDecoration(labelText: 'HEX'),
            onChanged: _fromHex,
          ),
          const SizedBox(height: 8),
          _slider('R', r, 255, Colors.red, (x) {
            r = x;
            _syncHsl();
          }),
          _slider('G', g, 255, Colors.green, (x) {
            g = x;
            _syncHsl();
          }),
          _slider('B', b, 255, Colors.blue, (x) {
            b = x;
            _syncHsl();
          }),
          const Divider(),
          _slider('H', h, 360, palette[5], (x) {
            h = x;
            hslChanged();
          }),
          _slider('S', s, 100, palette[4], (x) {
            s = x;
            hslChanged();
          }),
          _slider('L', l, 100, palette[6], (x) {
            l = x;
            hslChanged();
          }),
        ]),
      ),
      const SizedBox(height: 8),
      for (final v in [_hex, rgb, hslS, flutter])
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Glass(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            onTap: () => copyText(context, v),
            child: Row(children: [
              Expanded(
                child: Text(v,
                    textDirection: TextDirection.ltr,
                    textAlign: TextAlign.left,
                    style: const TextStyle(fontFamily: 'monospace')),
              ),
              const Icon(Icons.copy, size: 16),
            ]),
          ),
        ),
      const SizedBox(height: 8),
      const Text('رنگ‌های هماهنگ (لمس = انتخاب)'),
      const SizedBox(height: 8),
      Row(
        children: [0, 30, 150, 180, 210, 330].map((d) {
          final x = HSLColor.fromAHSL(1, (h + d) % 360, s / 100, l / 100)
              .toColor();
          return Expanded(
            child: GestureDetector(
              onTap: () {
                setState(() {
                  _setRgb(x);
                  _syncHsl();
                });
                hex.text = _hex;
              },
              child: Container(
                height: 44,
                margin: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                    color: x, borderRadius: BorderRadius.circular(12)),
              ),
            ),
          );
        }).toList(),
      ),
    ]);
  }
}

// ======================= جدول درستی =======================
/// تجزیه عبارت منطقی. عملگرها به ترتیب اولویت:
/// ! (نقیض)، & (و)، ^ (یای انحصاری)، | (یا)، -> (شرطی)، <-> (دوشرطی)
/// واژه‌های فارسی هم پذیرفته می‌شوند: نقیض/نه، و، یا، یای‌انحصاری
class _LogicParser {
  final String src;
  int i = 0;
  late List<String> vars;
  _LogicParser(String s) : src = _normalize(s) {
    vars = RegExp(r'[A-Za-z]')
        .allMatches(src)
        .map((m) => m[0]!.toUpperCase())
        .toSet()
        .toList()
      ..sort();
  }

  /// یکسان‌سازی نمادها و واژه‌ها به نمادهای ساده
  static String _normalize(String s) {
    // واژه‌های انگلیسی (فقط وقتی جدا نوشته شوند؛ پس قبل از حذف فاصله)
    final t = s
        .replaceAll(RegExp(r'\bAND\b', caseSensitive: false), '&')
        .replaceAll(RegExp(r'\bXOR\b', caseSensitive: false), '^')
        .replaceAll(RegExp(r'\bOR\b', caseSensitive: false), '|')
        .replaceAll(RegExp(r'\bNOT\b', caseSensitive: false), '!')
        .replaceAll('\u200c', '') // نیم‌فاصله
        .replaceAll(RegExp(r'\s+'), '')
        .replaceAll('¬', '!')
        .replaceAll('~', '!')
        .replaceAll('∧', '&')
        .replaceAll('∨', '|')
        .replaceAll('⊕', '^')
        .replaceAll('↔', '<->')
        .replaceAll('⇔', '<->')
        .replaceAll('→', '->')
        .replaceAll('⇒', '->')
        .replaceAll('&&', '&')
        .replaceAll('||', '|');
    // واژه‌های فارسی؛ ترتیب مهم است (یای‌انحصاری قبل از یا)
    return t
        .replaceAll('یایانحصاری', '^')
        .replaceAll('نقیض', '!')
        .replaceAll('نه', '!')
        .replaceAll('یا', '|')
        .replaceAll('و', '&');
  }

  late Map<String, bool> env;

  bool eval(Map<String, bool> e) {
    env = e;
    i = 0;
    final v = _iff();
    if (i != src.length) {
      throw FormatException('نماد نامعتبر در جایگاه ${faNum(i + 1)}');
    }
    return v;
  }

  bool _eat(String t) {
    if (src.startsWith(t, i)) {
      i += t.length;
      return true;
    }
    return false;
  }

  bool _iff() {
    var a = _imp();
    while (_eat('<->')) {
      final b = _imp();
      a = a == b;
    }
    return a;
  }

  bool _imp() {
    final a = _or();
    if (_eat('->')) {
      final b = _imp(); // راست‌گرد
      return !a || b;
    }
    return a;
  }

  bool _or() {
    var a = _xor();
    while (_eat('|')) {
      final b = _xor();
      a = a || b;
    }
    return a;
  }

  bool _xor() {
    var a = _and();
    while (_eat('^')) {
      final b = _and();
      a = a != b;
    }
    return a;
  }

  bool _and() {
    var a = _not();
    while (_eat('&')) {
      final b = _not();
      a = a && b;
    }
    return a;
  }

  bool _not() {
    if (_eat('!')) return !_not();
    if (_eat('(')) {
      final v = _iff();
      if (!_eat(')')) throw const FormatException('پرانتز بسته نشده');
      return v;
    }
    if (_eat('1')) return true;
    if (_eat('0')) return false;
    if (i < src.length && RegExp(r'[A-Za-z]').hasMatch(src[i])) {
      return env[src[i++].toUpperCase()]!;
    }
    if (i >= src.length) {
      throw const FormatException('عبارت ناقص است (متغیر یا پرانتز کم است)');
    }
    throw FormatException('انتظار متغیر در جایگاه ${faNum(i + 1)}');
  }
}

class _TruthTab extends StatefulWidget {
  const _TruthTab();

  @override
  State<_TruthTab> createState() => _TruthTabState();
}

class _TruthTabState extends State<_TruthTab> {
  final ctl = TextEditingController(text: '(A & B) -> !C');

  @override
  void dispose() {
    ctl.dispose();
    super.dispose();
  }

  void _ins(String s) {
    final sel = ctl.selection;
    final t = ctl.text;
    final at = sel.isValid ? sel.start : t.length;
    final end = sel.isValid ? sel.end : t.length;
    ctl.value = TextEditingValue(
        text: t.replaceRange(at, end, s),
        selection: TextSelection.collapsed(offset: at + s.length));
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    String? err;
    List<String> vars = [];
    final rows = <(List<bool>, bool)>[];
    try {
      if (ctl.text.trim().isEmpty) throw const FormatException('عبارتی بنویس');
      final p = _LogicParser(ctl.text);
      vars = p.vars;
      if (vars.length > 6) throw const FormatException('حداکثر ۶ متغیر');
      final n = vars.length;
      for (var m = 0; m < (1 << n); m++) {
        final vals = List.generate(n, (k) => (m >> (n - 1 - k)) & 1 == 0);
        rows.add(
            (vals, p.eval({for (var k = 0; k < n; k++) vars[k]: vals[k]})));
      }
    } on FormatException catch (e) {
      err = e.message;
      rows.clear();
    }
    final trues = rows.where((r) => r.$2).length;
    final kind = rows.isEmpty
        ? ''
        : trues == rows.length
            ? 'همیشه درست (راستگو / Tautology)'
            : trues == 0
                ? 'همیشه نادرست (تناقض)'
                : 'ممکن (${faNum(trues)} حالت درست از ${faNum(rows.length)})';
    final cs = Theme.of(context).colorScheme;
    Widget cell(String t, {bool bold = false, Color? color}) => Padding(
        padding: const EdgeInsets.all(6),
        child: Text(t,
            textAlign: TextAlign.center,
            style: TextStyle(
                fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
                color: color)));
    return ListView(padding: const EdgeInsets.all(16), children: [
      _info(
          'عبارت منطقی با متغیرهای A تا Z بنویس (حداکثر ۶ متغیر)؛ جدول درستی و نوع عبارت ساخته می‌شود.',
          2),
      const SizedBox(height: 14),
      Directionality(
        textDirection: TextDirection.ltr,
        child: TextField(
          controller: ctl,
          style: const TextStyle(fontFamily: 'monospace', fontSize: 18),
          decoration: InputDecoration(
              labelText: 'عبارت منطقی', errorText: err, errorMaxLines: 2),
          onChanged: (_) => setState(() {}),
        ),
      ),
      const SizedBox(height: 8),
      Directionality(
        textDirection: TextDirection.ltr,
        child: Wrap(
          spacing: 6,
          runSpacing: 6,
          children: ['A', 'B', 'C', '!', '&', '|', '^', '->', '<->', '(', ')']
              .map((s) => ActionChip(label: Text(s), onPressed: () => _ins(s)))
              .toList(),
        ),
      ),
      const SizedBox(height: 12),
      Glass(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('راهنمای عملگرها (از بیشترین اولویت):',
              style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          for (final o in const [
            ('!  ~  ¬', 'نقیض — «نقیض» یا «نه»'),
            ('&  ∧', 'و — «و» یا AND'),
            ('^  ⊕', 'یای انحصاری — «یای‌انحصاری» یا XOR'),
            ('|  ∨', 'یا — «یا» یا OR'),
            ('->  →', 'شرطی (اگر … آنگاه)'),
            ('<->  ↔', 'دوشرطی (اگر و تنها اگر)'),
            ('0  1', 'مقدار ثابت نادرست / درست'),
          ])
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(children: [
                SizedBox(
                    width: 70,
                    child: Text(o.$1,
                        textDirection: TextDirection.ltr,
                        style: const TextStyle(fontFamily: 'monospace'))),
                Expanded(
                    child: Text(o.$2, style: const TextStyle(fontSize: 12))),
              ]),
            ),
          const SizedBox(height: 4),
          const Text('مثال: نقیض A و B یا C',
              style: TextStyle(fontSize: 12)),
        ]),
      ),
      if (kind.isNotEmpty) ...[
        const SizedBox(height: 12),
        Glass(
            tint: palette[2],
            child: Text(kind,
                style: const TextStyle(fontWeight: FontWeight.w700))),
      ],
      const SizedBox(height: 12),
      if (rows.isNotEmpty)
        Directionality(
          textDirection: TextDirection.ltr,
          child: Glass(
            padding: const EdgeInsets.all(8),
            child: Table(
              border: TableBorder(
                  horizontalInside:
                      BorderSide(color: cs.outlineVariant.withOpacity(.5))),
              children: [
                TableRow(children: [
                  for (final v in vars) cell(v, bold: true),
                  cell('نتیجه', bold: true),
                ]),
                for (final r in rows)
                  TableRow(children: [
                    for (final x in r.$1) cell(x ? 'T' : 'F'),
                    cell(r.$2 ? 'T' : 'F',
                        bold: true, color: r.$2 ? palette[2] : palette[8]),
                  ]),
              ],
            ),
          ),
        ),
    ]);
  }
}
