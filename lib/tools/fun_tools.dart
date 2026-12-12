import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/reminders.dart';
import '../utils/fa.dart';
import '../widgets/glass.dart';
import 'dev_tools.dart' show copyText;

// ======================= تبدیل رنگ =======================
class ColorToolScreen extends StatefulWidget {
  const ColorToolScreen({super.key});

  @override
  State<ColorToolScreen> createState() => _ColorToolScreenState();
}

class _ColorToolScreenState extends State<ColorToolScreen> {
  double r = 108, g = 99, b = 255;
  final hex = TextEditingController(text: '#6C63FF');

  Color get c => Color.fromARGB(255, r.round(), g.round(), b.round());
  String get _hex => '#${[
        r,
        g,
        b
      ].map((v) => v.round().toRadixString(16).padLeft(2, '0')).join().toUpperCase()}';

  void _fromHex(String s) {
    var t = s.trim().replaceAll('#', '');
    if (t.length == 3) t = t.split('').map((x) => '$x$x').join();
    if (t.length != 6) return;
    final v = int.tryParse(t, radix: 16);
    if (v == null) return;
    setState(() {
      r = ((v >> 16) & 255).toDouble();
      g = ((v >> 8) & 255).toDouble();
      b = (v & 255).toDouble();
    });
  }

  @override
  Widget build(BuildContext context) {
    final hsl = HSLColor.fromColor(c);
    final rgb = 'rgb(${r.round()}, ${g.round()}, ${b.round()})';
    final hslS =
        'hsl(${hsl.hue.round()}, ${(hsl.saturation * 100).round()}%, ${(hsl.lightness * 100).round()}%)';
    final flutter = 'Color(0xFF${_hex.substring(1)})';
    final light = c.computeLuminance() > .5;
    Widget slider(String n, double v, Color col, void Function(double) f) =>
        Row(children: [
          SizedBox(width: 20, child: Text(n)),
          Expanded(
            child: Slider(
                value: v,
                max: 255,
                activeColor: col,
                onChanged: (x) {
                  setState(() => f(x));
                  hex.text = _hex;
                }),
          ),
          SizedBox(width: 34, child: Text(faNum(v.round()))),
        ]);
    return Scaffold(
      appBar: AppBar(title: const Text('تبدیل رنگ')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Container(
          height: 130,
          alignment: Alignment.center,
          decoration: BoxDecoration(
              color: c,
              borderRadius: BorderRadius.circular(26),
              boxShadow: [
                BoxShadow(
                    color: c.withOpacity(.4),
                    blurRadius: 20,
                    offset: const Offset(0, 8))
              ]),
          child: Text(_hex,
              style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: light ? Colors.black87 : Colors.white)),
        ),
        const SizedBox(height: 14),
        Directionality(
          textDirection: TextDirection.ltr,
          child: TextField(
            controller: hex,
            decoration: const InputDecoration(labelText: 'HEX'),
            onChanged: _fromHex,
          ),
        ),
        Directionality(
          textDirection: TextDirection.ltr,
          child: Column(children: [
            slider('R', r, Colors.red, (x) => r = x),
            slider('G', g, Colors.green, (x) => g = x),
            slider('B', b, Colors.blue, (x) => b = x),
          ]),
        ),
        for (final v in [_hex, rgb, hslS, flutter])
          Card(
            child: ListTile(
              dense: true,
              title: Text(v, textDirection: TextDirection.ltr),
              trailing: const Icon(Icons.copy, size: 18),
              onTap: () => copyText(context, v),
            ),
          ),
        const SizedBox(height: 8),
        const Text('رنگ‌های هماهنگ (لمس = انتخاب)'),
        const SizedBox(height: 8),
        Row(
          children: [0, 30, 150, 180, 210, 330].map((d) {
            final x = hsl.withHue((hsl.hue + d) % 360).toColor();
            return Expanded(
              child: GestureDetector(
                onTap: () {
                  setState(() {
                    r = x.red.toDouble();
                    g = x.green.toDouble();
                    b = x.blue.toDouble();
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
      ]),
    );
  }
}

// ======================= جدول درستی =======================
/// تجزیه عبارت منطقی. عملگرها به ترتیب اولویت:
/// ! (نقیض)، & (و)، ^ (یای انحصاری)، | (یا)، -> (شرطی)، <-> (دوشرطی)
class Logic {
  final String src;
  int i = 0;
  late List<String> vars;
  Logic(String s)
      : src = s
            .replaceAll('¬', '!')
            .replaceAll('~', '!')
            .replaceAll('∧', '&')
            .replaceAll('∨', '|')
            .replaceAll('⊕', '^')
            .replaceAll('↔', '<->')
            .replaceAll('→', '->')
            .replaceAll(RegExp(r'\bAND\b', caseSensitive: false), '&')
            .replaceAll(RegExp(r'\bXOR\b', caseSensitive: false), '^')
            .replaceAll(RegExp(r'\bOR\b', caseSensitive: false), '|')
            .replaceAll(RegExp(r'\bNOT\b', caseSensitive: false), '!')
            .replaceAll(' ', '') {
    vars = RegExp(r'[A-Za-z]')
        .allMatches(src)
        .map((m) => m[0]!.toUpperCase())
        .toSet()
        .toList()
      ..sort();
  }

  late Map<String, bool> env;

  bool eval(Map<String, bool> e) {
    env = e;
    i = 0;
    final v = _iff();
    if (i != src.length) {
      throw FormatException('نماد نامعتبر در جایگاه ${i + 1}');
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
      final b = _imp(); // راست‌گرد؛ اول سمت راست کامل خوانده شود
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
    throw FormatException('انتظار متغیر در جایگاه ${i + 1}');
  }
}

class TruthTableScreen extends StatefulWidget {
  const TruthTableScreen({super.key});

  @override
  State<TruthTableScreen> createState() => _TruthTableScreenState();
}

class _TruthTableScreenState extends State<TruthTableScreen> {
  final ctl = TextEditingController(text: '(A & B) -> !C');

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
      final l = Logic(ctl.text);
      vars = l.vars;
      if (vars.length > 6) throw const FormatException('حداکثر ۶ متغیر');
      final n = vars.length;
      for (var m = 0; m < (1 << n); m++) {
        final vals = List.generate(n, (k) => (m >> (n - 1 - k)) & 1 == 0);
        rows.add(
            (vals, l.eval({for (var k = 0; k < n; k++) vars[k]: vals[k]})));
      }
    } on FormatException catch (e) {
      err = e.message;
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
    return Scaffold(
      appBar: AppBar(title: const Text('جدول درستی')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Directionality(
          textDirection: TextDirection.ltr,
          child: TextField(
            controller: ctl,
            style: const TextStyle(fontFamily: 'monospace', fontSize: 18),
            decoration:
                InputDecoration(labelText: 'عبارت منطقی', errorText: err),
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
                .map(
                    (s) => ActionChip(label: Text(s), onPressed: () => _ins(s)))
                .toList(),
          ),
        ),
        const SizedBox(height: 6),
        const Text('! نقیض · & و · | یا · ^ یای انحصاری · -> شرطی · <-> دوشرطی',
            style: TextStyle(fontSize: 12)),
        if (kind.isNotEmpty) ...[
          const SizedBox(height: 12),
          Glass(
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
                    for (final v in vars)
                      Padding(
                          padding: const EdgeInsets.all(6),
                          child: Text(v,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w800))),
                    const Padding(
                        padding: EdgeInsets.all(6),
                        child: Text('نتیجه',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontWeight: FontWeight.w800))),
                  ]),
                  for (final r in rows)
                    TableRow(children: [
                      for (final v in r.$1)
                        Padding(
                            padding: const EdgeInsets.all(5),
                            child: Text(v ? 'T' : 'F',
                                textAlign: TextAlign.center)),
                      Container(
                        margin: const EdgeInsets.all(2),
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                            color: (r.$2 ? Colors.green : Colors.red)
                                .withOpacity(.15),
                            borderRadius: BorderRadius.circular(6)),
                        child: Text(r.$2 ? 'T' : 'F',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: r.$2 ? Colors.green : Colors.red)),
                      ),
                    ]),
                ],
              ),
            ),
          ),
      ]),
    );
  }
}

// ======================= قرعه‌کشی =======================
class RandomScreen extends StatefulWidget {
  const RandomScreen({super.key});

  @override
  State<RandomScreen> createState() => _RandomScreenState();
}

class _RandomScreenState extends State<RandomScreen> {
  final _rnd = Random.secure();
  final names = TextEditingController();
  final minC = TextEditingController(text: '1'),
      maxC = TextEditingController(text: '100');
  String result = '🎲';
  int _n = 0; // برای پویانمایی هر بار نتیجه

  void _show(String s) {
    HapticFeedback.mediumImpact();
    setState(() {
      result = s;
      _n++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final list = names.text
        .split('\n')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    return Scaffold(
      appBar: AppBar(title: const Text('قرعه‌کشی')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Glass(
          child: SizedBox(
            height: 110,
            child: Center(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                transitionBuilder: (c, a) =>
                    ScaleTransition(scale: a, child: c),
                child: Text(result,
                    key: ValueKey(_n),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 34, fontWeight: FontWeight.w800)),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
              child: FilledButton.tonalIcon(
                  onPressed: () => _show(_rnd.nextBool() ? 'شیر 🦁' : 'خط ✍️'),
                  icon: const Icon(Icons.toll),
                  label: const Text('سکه'))),
          const SizedBox(width: 10),
          Expanded(
              child: FilledButton.tonalIcon(
                  onPressed: () => _show('🎲 ${faNum(_rnd.nextInt(6) + 1)}'),
                  icon: const Icon(Icons.casino_outlined),
                  label: const Text('تاس'))),
        ]),
        const GlassHeader('عدد تصادفی'),
        Row(children: [
          Expanded(
              child: TextField(
                  controller: minC,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'از'))),
          const SizedBox(width: 10),
          Expanded(
              child: TextField(
                  controller: maxC,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'تا'))),
          const SizedBox(width: 10),
          FilledButton(
              onPressed: () {
                final a = int.tryParse(minC.text) ?? 1,
                    b = int.tryParse(maxC.text) ?? 100;
                final lo = min(a, b), hi = max(a, b);
                _show(faNum(lo + _rnd.nextInt(hi - lo + 1)));
              },
              child: const Text('بزن')),
        ]),
        const GlassHeader('انتخاب از فهرست'),
        TextField(
          controller: names,
          minLines: 3,
          maxLines: 8,
          decoration: const InputDecoration(hintText: 'هر خط یک نام یا گزینه'),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
              child: FilledButton(
                  onPressed: list.isEmpty
                      ? null
                      : () => _show(list[_rnd.nextInt(list.length)]),
                  child: const Text('یکی را انتخاب کن'))),
          const SizedBox(width: 10),
          Expanded(
              child: OutlinedButton(
                  onPressed: list.length < 2
                      ? null
                      : () {
                          final l = [...list]..shuffle(_rnd);
                          names.text = l.join('\n');
                          _show('به‌هم ریخته شد 🔀');
                        },
                  child: const Text('بُر زدن ترتیب'))),
        ]),
      ]),
    );
  }
}

// ======================= تایمر معکوس =======================
class TimerScreen extends StatefulWidget {
  const TimerScreen({super.key});

  @override
  State<TimerScreen> createState() => _TimerScreenState();
}

class _TimerScreenState extends State<TimerScreen> {
  int total = 10 * 60; // ثانیه
  DateTime? endAt; // زمان پایان (اگر در حال اجرا)
  int? pausedLeft; // ثانیه‌های باقی‌مانده هنگام توقف
  Timer? _tick;
  final label = TextEditingController();

  int get left {
    if (endAt != null) {
      return max(
          0, endAt!.difference(DateTime.now()).inMilliseconds ~/ 1000 + 1);
    }
    return pausedLeft ?? total;
  }

  void _start() {
    endAt = DateTime.now().add(Duration(seconds: pausedLeft ?? total));
    pausedLeft = null;
    Reminders.instance.scheduleTimer(endAt!, label.text.trim());
    _tick?.cancel();
    _tick = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (!mounted) return;
      if (endAt != null && DateTime.now().isAfter(endAt!)) {
        _tick?.cancel();
        endAt = null;
        pausedLeft = null;
        HapticFeedback.vibrate();
        SystemSound.play(SystemSoundType.alert);
        showDialog(
            context: context,
            builder: (_) => AlertDialog(
                  title: const Text('⏰ زمان تمام شد'),
                  content: Text(label.text.trim().isEmpty
                      ? 'تایمر به پایان رسید'
                      : label.text.trim()),
                ));
      }
      setState(() {});
    });
    setState(() {});
  }

  void _pause() {
    pausedLeft = left;
    endAt = null;
    _tick?.cancel();
    Reminders.instance.cancelTimer();
    setState(() {});
  }

  void _reset() {
    endAt = null;
    pausedLeft = null;
    _tick?.cancel();
    Reminders.instance.cancelTimer();
    setState(() {});
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  String _fmt(int s) {
    final h = s ~/ 3600, m = (s % 3600) ~/ 60, x = s % 60;
    String two(int v) => v.toString().padLeft(2, '0');
    return faNum(h > 0 ? '$h:${two(m)}:${two(x)}' : '${two(m)}:${two(x)}');
  }

  @override
  Widget build(BuildContext context) {
    final running = endAt != null;
    final idle = !running && pausedLeft == null;
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('تایمر معکوس')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Center(
          child: Ring(
            value: total == 0 ? 0 : left / total,
            color: cs.primary,
            size: 230,
            center: Text(_fmt(left),
                style:
                    const TextStyle(fontSize: 44, fontWeight: FontWeight.w800)),
          ),
        ),
        const SizedBox(height: 20),
        if (idle) ...[
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [1, 3, 5, 10, 15, 20, 30, 45, 60, 90]
                .map((m) => ChoiceChip(
                      label: Text('${faNum(m)} دقیقه'),
                      selected: total == m * 60,
                      onSelected: (_) => setState(() => total = m * 60),
                    ))
                .toList(),
          ),
          const SizedBox(height: 8),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            IconButton.filledTonal(
                onPressed:
                    total > 60 ? () => setState(() => total -= 60) : null,
                icon: const Icon(Icons.remove)),
            const SizedBox(width: 12),
            const Text('یک دقیقه'),
            const SizedBox(width: 12),
            IconButton.filledTonal(
                onPressed: () => setState(() => total += 60),
                icon: const Icon(Icons.add)),
          ]),
          const SizedBox(height: 8),
          TextField(
              controller: label,
              decoration: const InputDecoration(
                  labelText: 'برچسب (اختیاری)',
                  hintText: 'مثلاً پایان آزمون تمرینی')),
        ],
        const SizedBox(height: 16),
        Row(children: [
          Expanded(
            child: FilledButton.icon(
              onPressed: total == 0 ? null : (running ? _pause : _start),
              icon: Icon(running ? Icons.pause : Icons.play_arrow),
              label: Text(running ? 'توقف' : (idle ? 'شروع' : 'ادامه')),
            ),
          ),
          if (!idle) ...[
            const SizedBox(width: 10),
            Expanded(
                child: OutlinedButton.icon(
                    onPressed: _reset,
                    icon: const Icon(Icons.stop),
                    label: const Text('پایان'))),
          ],
        ]),
        const SizedBox(height: 12),
        const Text(
            'اگر از برنامه بیرون بروی، پایان زمان با اعلان خبر داده می‌شود.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12)),
      ]),
    );
  }
}
