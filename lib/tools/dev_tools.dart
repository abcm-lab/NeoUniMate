import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../utils/fa.dart';
import '../widgets/glass.dart';

/// کپی متن و نمایش پیام کوتاه
Future<void> copyText(BuildContext context, String text) async {
  await Clipboard.setData(ClipboardData(text: text));
  if (context.mounted) {
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('کپی شد')));
  }
}

/// یک ردیف خروجی قابل کپی (متن انگلیسی و چپ‌به‌راست)
class OutRow extends StatelessWidget {
  final String label;
  final String value;
  final int color;
  const OutRow(this.label, this.value, {super.key, this.color = 4});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Glass(
          padding: const EdgeInsets.all(12),
          onTap: value.isEmpty ? null : () => copyText(context, value),
          child: Row(children: [
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: Theme.of(context).textTheme.bodySmall),
                    const SizedBox(height: 2),
                    SelectableText(value.isEmpty ? '—' : value,
                        textDirection: TextDirection.ltr,
                        style: const TextStyle(
                            fontFamily: 'monospace', fontSize: 14)),
                  ]),
            ),
            Icon(Icons.copy, size: 16, color: palette[color]),
          ]),
        ),
      );
}

// ======================= ساخت رمز عبور =======================
class PasswordScreen extends StatefulWidget {
  const PasswordScreen({super.key});

  @override
  State<PasswordScreen> createState() => _PasswordScreenState();
}

class _PasswordScreenState extends State<PasswordScreen> {
  double length = 16;
  bool upper = true,
      lower = true,
      digits = true,
      symbols = true,
      noSimilar = true;
  String pass = '';
  final _rnd = Random.secure();

  @override
  void initState() {
    super.initState();
    _gen();
  }

  void _gen() {
    var u = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ',
        l = 'abcdefghijklmnopqrstuvwxyz',
        d = '0123456789';
    const s = '!@#\$%^&*()-_=+[]{};:,.?';
    if (noSimilar) {
      u = u.replaceAll(RegExp('[IO]'), '');
      l = l.replaceAll(RegExp('[l]'), '');
      d = d.replaceAll(RegExp('[01]'), '');
    }
    final sets = [if (upper) u, if (lower) l, if (digits) d, if (symbols) s];
    if (sets.isEmpty) {
      setState(() => pass = '');
      return;
    }
    // از هر گروه انتخاب‌شده حداقل یک کاراکتر
    final chars = [for (final set in sets) set[_rnd.nextInt(set.length)]];
    final all = sets.join();
    while (chars.length < length.round()) {
      chars.add(all[_rnd.nextInt(all.length)]);
    }
    chars.shuffle(_rnd);
    setState(() => pass = chars.join());
  }

  /// قدرت تقریبی بر اساس آنتروپی (بیت)
  (String, double, Color) get _strength {
    var pool = 0;
    if (upper) pool += 26;
    if (lower) pool += 26;
    if (digits) pool += 10;
    if (symbols) pool += 23;
    final bits = pool == 0 ? 0.0 : pass.length * log(pool) / ln2;
    if (bits < 40) return ('ضعیف', .25, Colors.red);
    if (bits < 60) return ('متوسط', .5, Colors.orange);
    if (bits < 80) return ('قوی', .75, Colors.lightGreen);
    return ('خیلی قوی', 1, Colors.green);
  }

  @override
  Widget build(BuildContext context) {
    final st = _strength;
    Widget sw(String t, bool v, void Function(bool) f) => SwitchListTile(
        dense: true,
        title: Text(t),
        value: v,
        onChanged: (x) {
          f(x);
          _gen();
        });
    return Scaffold(
      appBar: AppBar(title: const Text('ساخت رمز عبور')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Glass(
          onTap: pass.isEmpty ? null : () => copyText(context, pass),
          child: Column(children: [
            SelectableText(pass.isEmpty ? 'یک گروه را روشن کن' : pass,
                textAlign: TextAlign.center,
                textDirection: TextDirection.ltr,
                style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 20,
                    fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            StripedProgress(value: st.$2, color: st.$3, label: st.$1),
          ]),
        ),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
              child: FilledButton.icon(
                  onPressed: _gen,
                  icon: const Icon(Icons.refresh),
                  label: const Text('رمز تازه'))),
          const SizedBox(width: 10),
          Expanded(
              child: OutlinedButton.icon(
                  onPressed:
                      pass.isEmpty ? null : () => copyText(context, pass),
                  icon: const Icon(Icons.copy),
                  label: const Text('کپی'))),
        ]),
        const SizedBox(height: 10),
        Text('طول: ${faNum(length.round())} کاراکتر'),
        Slider(
            value: length,
            min: 6,
            max: 40,
            divisions: 34,
            onChanged: (v) => setState(() => length = v),
            onChangeEnd: (_) => _gen()),
        sw('حروف بزرگ A-Z', upper, (v) => upper = v),
        sw('حروف کوچک a-z', lower, (v) => lower = v),
        sw('اعداد 0-9', digits, (v) => digits = v),
        sw('نمادها !@#…', symbols, (v) => symbols = v),
        sw('بدون حروف شبیه (O و 0، l و 1)', noSimilar, (v) => noSimilar = v),
        const Padding(
          padding: EdgeInsets.all(8),
          child: Text('رمز فقط روی گوشی ساخته می‌شود و جایی ذخیره نمی‌شود.',
              style: TextStyle(fontSize: 12)),
        ),
      ]),
    );
  }
}

// ======================= هش =======================
class HashScreen extends StatefulWidget {
  const HashScreen({super.key});

  @override
  State<HashScreen> createState() => _HashScreenState();
}

class _HashScreenState extends State<HashScreen> {
  final ctl = TextEditingController();

  @override
  Widget build(BuildContext context) {
    final b = utf8.encode(ctl.text);
    final has = ctl.text.isNotEmpty;
    return Scaffold(
      appBar: AppBar(title: const Text('هش (MD5 و SHA)')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        TextField(
          controller: ctl,
          minLines: 2,
          maxLines: 6,
          decoration: const InputDecoration(hintText: 'متن ورودی'),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 14),
        OutRow('MD5', has ? md5.convert(b).toString() : '', color: 0),
        OutRow('SHA-1', has ? sha1.convert(b).toString() : '', color: 1),
        OutRow('SHA-256', has ? sha256.convert(b).toString() : '', color: 2),
        OutRow('SHA-512', has ? sha512.convert(b).toString() : '', color: 3),
        const Text('هش یک‌طرفه است و برگشت‌پذیر نیست. لمس هر کادر = کپی.',
            style: TextStyle(fontSize: 12)),
      ]),
    );
  }
}

// ======================= JSON =======================
class JsonScreen extends StatefulWidget {
  const JsonScreen({super.key});

  @override
  State<JsonScreen> createState() => _JsonScreenState();
}

class _JsonScreenState extends State<JsonScreen> {
  final ctl = TextEditingController();
  String? error;
  String info = '';

  void _run(bool pretty) {
    try {
      final v = jsonDecode(ctl.text);
      final out = pretty
          ? const JsonEncoder.withIndent('  ').convert(v)
          : jsonEncode(v);
      setState(() {
        ctl.text = out;
        error = null;
        info = v is Map
            ? 'شیء با ${faNum(v.length)} کلید'
            : v is List
                ? 'آرایه با ${faNum(v.length)} عضو'
                : 'مقدار ساده';
      });
    } on FormatException catch (e) {
      setState(() {
        error =
            'JSON نامعتبر: ${e.message}${e.offset != null ? ' (کاراکتر ${faNum(e.offset!)})' : ''}';
        info = '';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('مرتب‌ساز JSON'), actions: [
        IconButton(
            icon: const Icon(Icons.content_paste),
            onPressed: () async {
              final d = await Clipboard.getData('text/plain');
              if (d?.text != null) setState(() => ctl.text = d!.text!);
            }),
        IconButton(
            icon: const Icon(Icons.copy),
            onPressed: () => copyText(context, ctl.text)),
      ]),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Directionality(
          textDirection: TextDirection.ltr,
          child: TextField(
            controller: ctl,
            minLines: 10,
            maxLines: 22,
            style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
            decoration: const InputDecoration(hintText: '{"name": "UniMate"}'),
          ),
        ),
        const SizedBox(height: 10),
        if (error != null)
          Text(error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error)),
        if (info.isNotEmpty)
          Text('✓ معتبر · $info', style: const TextStyle(color: Colors.green)),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
              child: FilledButton(
                  onPressed: () => _run(true), child: const Text('مرتب‌سازی'))),
          const SizedBox(width: 10),
          Expanded(
              child: OutlinedButton(
                  onPressed: () => _run(false),
                  child: const Text('فشرده‌سازی'))),
        ]),
      ]),
    );
  }
}

// ======================= Regex =======================
class RegexScreen extends StatefulWidget {
  const RegexScreen({super.key});

  @override
  State<RegexScreen> createState() => _RegexScreenState();
}

class _RegexScreenState extends State<RegexScreen> {
  final pattern = TextEditingController(text: r'\d+');
  final input = TextEditingController(text: 'ترم 1 سال 1405، کلاس 204');
  bool ignoreCase = false, multiLine = false;

  @override
  Widget build(BuildContext context) {
    RegExp? re;
    String? err;
    try {
      if (pattern.text.isNotEmpty) {
        re = RegExp(pattern.text,
            caseSensitive: !ignoreCase, multiLine: multiLine, unicode: true);
      }
    } on FormatException catch (e) {
      err = e.message;
    }
    final matches =
        re == null ? <RegExpMatch>[] : re.allMatches(input.text).toList();
    final cs = Theme.of(context).colorScheme;

    // متن با بخش‌های پیدا شده پررنگ
    final spans = <TextSpan>[];
    var last = 0;
    for (final m in matches) {
      if (m.end == m.start) continue;
      spans.add(TextSpan(text: input.text.substring(last, m.start)));
      spans.add(TextSpan(
          text: m[0],
          style: TextStyle(
              backgroundColor: cs.primary.withOpacity(.25),
              fontWeight: FontWeight.w700)));
      last = m.end;
    }
    spans.add(TextSpan(text: input.text.substring(last)));

    return Scaffold(
      appBar: AppBar(title: const Text('آزمایش Regex')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Directionality(
          textDirection: TextDirection.ltr,
          child: TextField(
            controller: pattern,
            style: const TextStyle(fontFamily: 'monospace'),
            decoration: InputDecoration(labelText: 'الگو', errorText: err),
            onChanged: (_) => setState(() {}),
          ),
        ),
        Wrap(spacing: 8, children: [
          FilterChip(
              label: const Text('بدون حساسیت به حروف (i)'),
              selected: ignoreCase,
              onSelected: (v) => setState(() => ignoreCase = v)),
          FilterChip(
              label: const Text('چندخطی (m)'),
              selected: multiLine,
              onSelected: (v) => setState(() => multiLine = v)),
        ]),
        const SizedBox(height: 8),
        TextField(
          controller: input,
          minLines: 3,
          maxLines: 8,
          decoration: const InputDecoration(labelText: 'متن آزمایشی'),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        Glass(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${faNum(matches.length)} مورد پیدا شد',
                style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Text.rich(TextSpan(
                children: spans, style: DefaultTextStyle.of(context).style)),
          ]),
        ),
        const SizedBox(height: 10),
        for (final (i, m) in matches.take(50).indexed)
          Card(
            child: ListTile(
              dense: true,
              leading: CircleAvatar(radius: 14, child: Text(faNum(i + 1))),
              title: Text(m[0] ?? '', textDirection: TextDirection.ltr),
              subtitle: m.groupCount == 0
                  ? Text('جایگاه ${faNum(m.start)}')
                  : Text(List.generate(m.groupCount,
                          (g) => 'گروه ${faNum(g + 1)}: ${m[g + 1] ?? '-'}')
                      .join('  ·  ')),
            ),
          ),
      ]),
    );
  }
}
