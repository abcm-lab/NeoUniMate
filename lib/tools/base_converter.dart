import 'package:flutter/material.dart';

import '../utils/fa.dart';
import '../widgets/glass.dart';
import 'dev_tools.dart' show copyText;

/// صفحه مستقل تبدیل مبنا (برای سازگاری با فهرست ابزارها)
class BaseConverterScreen extends StatelessWidget {
  const BaseConverterScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('تبدیل مبنا')),
        body: const BaseConverterView(),
      );
}

/// بدنه تبدیل مبنا؛ در جعبه‌ابزار کامپیوتر هم استفاده می‌شود
class BaseConverterView extends StatefulWidget {
  const BaseConverterView({super.key});

  @override
  State<BaseConverterView> createState() => _BaseConverterViewState();
}

const _digits = '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ';

/// گروه‌بندی رشته از سمت راست (مثلاً هر ۴ رقم)
String _group(String s, int n, String sep) {
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % n == 0) b.write(sep);
    b.write(s[i]);
  }
  return b.toString();
}

/// صفر گذاشتن در چپ تا طول مضرب n شود
String _padTo(String s, int n) {
  final r = s.length % n;
  return r == 0 ? s : s.padLeft(s.length + n - r, '0');
}

class _BaseConverterViewState extends State<BaseConverterView> {
  int base = 10;
  int custom = 36; // مبنای دلخواه
  bool useCustom = false;
  final input = TextEditingController(text: '255');

  int get _inBase => useCustom ? custom : base;

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  /// خواندن ورودی؛ خروجی: (مقدار، خطا)
  (BigInt?, String?) _parse() {
    var t = input.text.trim().replaceAll(RegExp(r'[\s_,]'), '').toUpperCase();
    if (t.isEmpty) return (null, null);
    var neg = false;
    if (t.startsWith('-')) {
      neg = true;
      t = t.substring(1);
    }
    // پیشوندهای رایج برنامه‌نویسی
    final b = _inBase;
    if (b == 16 && t.startsWith('0X')) t = t.substring(2);
    if (b == 2 && t.startsWith('0B')) t = t.substring(2);
    if (b == 8 && t.startsWith('0O')) t = t.substring(2);
    if (t.isEmpty) return (null, 'عددی بعد از علامت وارد نشده');
    final allowed = _digits.substring(0, b);
    for (var i = 0; i < t.length; i++) {
      if (!allowed.contains(t[i])) {
        final range = b <= 10
            ? '0 تا ${b - 1}'
            : '0-9 و A-${_digits[b - 1]}';
        return (
          null,
          'رقم «${t[i]}» در مبنای ${faNum(b)} مجاز نیست (ارقام مجاز: $range)'
        );
      }
    }
    final v = BigInt.parse(t, radix: b);
    return (neg ? -v : v, null);
  }

  /// نمایش در یک مبنا با علامت منفی جدا
  String _fmt(BigInt v, int b) {
    final neg = v.isNegative;
    var s = v.abs().toRadixString(b).toUpperCase();
    if (b == 2) s = _group(_padTo(s, 4), 4, ' ');
    if (b == 16) s = _group(_padTo(s, 2), 2, ' ');
    if (b == 10) s = _group(s, 3, ',');
    return neg ? '-$s' : s;
  }

  /// مکمل دو برای n بیت (یا null اگر خارج از بازه)
  BigInt? _twos(BigInt v, int bits) {
    final full = BigInt.one << bits;
    final min = -(BigInt.one << (bits - 1));
    if (v < min || v >= full) return null;
    return v.isNegative ? v + full : v;
  }

  String _charInfo(BigInt v) {
    if (v.isNegative || v >= BigInt.from(128)) return '';
    final c = v.toInt();
    if (c == 32) return 'فاصله (Space)';
    if (c < 32 || c == 127) return 'کاراکتر کنترلی (غیرقابل نمایش)';
    return String.fromCharCode(c);
  }

  Widget _out(String label, String value, int color) => Padding(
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
                    const SizedBox(height: 4),
                    // اعداد همیشه چپ‌به‌راست تا علامت و گروه‌ها جابه‌جا نشوند
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: SizedBox(
                        width: double.infinity,
                        child: SelectableText(value.isEmpty ? '—' : value,
                            style: const TextStyle(
                                fontFamily: 'monospace', fontSize: 15)),
                      ),
                    ),
                  ]),
            ),
            const SizedBox(width: 8),
            Icon(Icons.copy, size: 16, color: palette[color % palette.length]),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final (v, err) = _parse();
    final outs = <(String, int)>[
      ('دودویی (BIN · مبنای ۲)', 2),
      ('هشت‌هشتی (OCT · مبنای ۸)', 8),
      ('دهدهی (DEC · مبنای ۱۰)', 10),
      ('شانزده‌شانزدهی (HEX · مبنای ۱۶)', 16),
      if (useCustom && ![2, 8, 10, 16].contains(custom))
        ('مبنای ${faNum(custom)}', custom),
    ];
    return ListView(padding: const EdgeInsets.all(16), children: [
      Glass(
        tint: palette[0],
        padding: const EdgeInsets.all(12),
        child: const Text(
            'عدد را در مبنای ورودی بنویس؛ معادلش در همه مبناها زنده نمایش داده می‌شود. لمس هر کادر = کپی.',
            style: TextStyle(fontSize: 13)),
      ),
      const SizedBox(height: 14),
      Directionality(
        textDirection: TextDirection.ltr,
        child: TextField(
          controller: input,
          style: const TextStyle(fontFamily: 'monospace', fontSize: 18),
          decoration: InputDecoration(
            labelText: 'عدد ورودی',
            errorText: err,
            errorMaxLines: 3,
            suffixIcon: IconButton(
                icon: const Icon(Icons.clear),
                onPressed: () => setState(input.clear)),
          ),
          onChanged: (_) => setState(() {}),
        ),
      ),
      const SizedBox(height: 12),
      const Text('مبنای ورودی:'),
      const SizedBox(height: 6),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final b in [2, 8, 10, 16])
          ChoiceChip(
            label: Text(faNum(b)),
            selected: !useCustom && base == b,
            onSelected: (_) => setState(() {
              base = b;
              useCustom = false;
            }),
          ),
        ChoiceChip(
          label: Text('دلخواه (${faNum(custom)})'),
          selected: useCustom,
          onSelected: (_) => setState(() => useCustom = true),
        ),
      ]),
      if (useCustom)
        Row(children: [
          Expanded(
            child: Slider(
              value: custom.toDouble(),
              min: 2,
              max: 36,
              divisions: 34,
              label: faNum(custom),
              onChanged: (x) => setState(() => custom = x.round()),
            ),
          ),
          Text('مبنای ${faNum(custom)}'),
        ]),
      const SizedBox(height: 12),
      for (final o in outs)
        _out(o.$1, v == null ? '' : _fmt(v, o.$2), o.$2),
      if (v != null) ...[
        const GlassHeader('مکمل دو (اعداد علامت‌دار)'),
        for (final bits in [8, 16, 32])
          Builder(builder: (_) {
            final t = _twos(v, bits);
            final txt = t == null
                ? ''
                : '${_group(t.toRadixString(2).padLeft(bits, '0'), 4, ' ')}\n0x${t.toRadixString(16).toUpperCase().padLeft(bits ~/ 4, '0')}';
            return _out(
                t == null
                    ? '${faNum(bits)} بیتی: خارج از بازه'
                    : '${faNum(bits)} بیتی',
                txt,
                bits ~/ 8);
          }),
        Glass(
          padding: const EdgeInsets.all(12),
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                    'تعداد بیت لازم: ${faNum(v.abs().bitLength == 0 ? 1 : v.abs().bitLength)}'),
                if (_charInfo(v).isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Row(children: [
                    const Text('کاراکتر ASCII: '),
                    Text(_charInfo(v),
                        style: const TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 16)),
                  ]),
                ],
              ]),
        ),
      ],
    ]);
  }
}
