import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../utils/fa.dart';

/// ماشین‌حساب ساده با پرانتز، درصد و تاریخچه
class CalculatorScreen extends StatelessWidget {
  const CalculatorScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('ماشین‌حساب')),
      body: const CalculatorBody());
}

/// بدنه ماشین‌حساب بدون Scaffold (با تاریخچه)
class CalculatorBody extends StatefulWidget {
  const CalculatorBody({super.key});

  @override
  State<CalculatorBody> createState() => _CalculatorBodyState();
}

class _CalculatorBodyState extends State<CalculatorBody>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  String expr = '';
  String result = '';
  final history = <(String, String)>[]; // (عبارت، نتیجه)

  static const keys = [
    'C',
    '(',
    ')',
    '÷',
    '7',
    '8',
    '9',
    '×',
    '4',
    '5',
    '6',
    '-',
    '1',
    '2',
    '3',
    '+',
    '%',
    '0',
    '.',
    '=',
  ];

  void _press(String k) {
    setState(() {
      switch (k) {
        case 'C':
          expr = '';
          result = '';
        case '=':
          final r = evaluate(expr);
          if (r != null) {
            final txt = formatNumber(r);
            history.insert(0, (expr, txt));
            if (history.length > 50) history.removeLast();
            expr = txt;
            result = '';
          } else {
            result = 'خطا';
          }
        default:
          expr += k;
          final r = evaluate(expr);
          result = r == null ? '' : formatNumber(r);
      }
    });
  }

  void _back() => setState(() {
        if (expr.isNotEmpty) expr = expr.substring(0, expr.length - 1);
        final r = evaluate(expr);
        result = r == null ? '' : formatNumber(r);
      });

  /// فهرست کامل تاریخچه؛ لمس = استفاده دوباره از نتیجه
  void _showHistory() {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: history.isEmpty
            ? const Padding(
                padding: EdgeInsets.all(32),
                child: Text('هنوز محاسبه‌ای انجام نشده'))
            : Column(mainAxisSize: MainAxisSize.min, children: [
                Row(children: [
                  const SizedBox(width: 16),
                  const Expanded(
                      child: Text('تاریخچه',
                          style: TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w700))),
                  TextButton.icon(
                      onPressed: () {
                        setState(history.clear);
                        Navigator.pop(ctx);
                      },
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('پاک کردن')),
                  const SizedBox(width: 8),
                ]),
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: history.length,
                    itemBuilder: (_, i) {
                      final h = history[i];
                      return ListTile(
                        title: Text(faNum(h.$1),
                            textDirection: TextDirection.ltr,
                            textAlign: TextAlign.left),
                        subtitle: Text('= ${faNum(h.$2)}',
                            textDirection: TextDirection.ltr,
                            textAlign: TextAlign.left,
                            style: const TextStyle(
                                fontSize: 18, fontWeight: FontWeight.w700)),
                        trailing: IconButton(
                            tooltip: 'کپی',
                            icon: const Icon(Icons.copy, size: 20),
                            onPressed: () => Clipboard.setData(
                                ClipboardData(text: h.$2))),
                        onTap: () {
                          setState(() {
                            expr = h.$2;
                            result = '';
                          });
                          Navigator.pop(ctx);
                        },
                      );
                    },
                  ),
                ),
              ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final cs = Theme.of(context).colorScheme;
    return Directionality(
      // ریاضی چپ‌به‌راست نوشته می‌شود
      textDirection: TextDirection.ltr,
      child: Column(children: [
        Expanded(
          child: ListView(
            reverse: true,
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
            children: [
              Text(faNum(result),
                  textAlign: TextAlign.right,
                  style: TextStyle(fontSize: 24, color: cs.onSurfaceVariant)),
              Text(faNum(expr.isEmpty ? '0' : expr),
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                      fontSize: 38, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              // سه محاسبه آخر؛ لمس = استفاده از نتیجه
              ...history.take(3).map((h) => InkWell(
                    onTap: () => setState(() {
                      expr = h.$2;
                      result = '';
                    }),
                    child: Text(faNum('${h.$1} = ${h.$2}'),
                        textAlign: TextAlign.right,
                        style: TextStyle(color: cs.onSurfaceVariant)),
                  )),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(children: [
            IconButton(
                tooltip: 'تاریخچه',
                onPressed: _showHistory,
                icon: const Icon(Icons.history)),
            IconButton(
                tooltip: 'کپی',
                onPressed: expr.isEmpty
                    ? null
                    : () {
                        final r = evaluate(expr);
                        Clipboard.setData(ClipboardData(
                            text: r == null ? expr : formatNumber(r)));
                        ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('کپی شد')));
                      },
                icon: const Icon(Icons.copy)),
            const Spacer(),
            IconButton(
                onPressed: _back, icon: const Icon(Icons.backspace_outlined)),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
          child: GridView.count(
            crossAxisCount: 4,
            shrinkWrap: true,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.35,
            physics: const NeverScrollableScrollPhysics(),
            children: keys.map((k) {
              final isOp = '÷×-+='.contains(k);
              final isFn = 'C()%'.contains(k);
              return Material(
                color: k == '='
                    ? cs.primary
                    : isOp
                        ? cs.primaryContainer
                        : isFn
                            ? cs.secondaryContainer
                            : cs.surfaceContainerHighest.withOpacity(.6),
                borderRadius: BorderRadius.circular(20),
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => _press(k),
                  child: Center(
                    child: Text(faNum(k),
                        style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w600,
                            color: k == '=' ? cs.onPrimary : null)),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ]),
    );
  }
}

/// نمایش عدد بدون صفرهای اضافه
String formatNumber(double v) {
  if (v == v.roundToDouble() && v.abs() < 1e15) return v.toInt().toString();
  var s = v.toStringAsFixed(8);
  s = s.replaceFirst(RegExp(r'0+$'), '');
  return s.endsWith('.') ? s.substring(0, s.length - 1) : s;
}

/// محاسبه عبارت (تجزیه بازگشتی). اگر عبارت ناقص باشد null برمی‌گرداند.
double? evaluate(String input) {
  final s = input.replaceAll('×', '*').replaceAll('÷', '/');
  if (s.isEmpty) return null;
  var i = 0;

  double? number() {
    final start = i;
    while (i < s.length && ('0123456789.'.contains(s[i]))) {
      i++;
    }
    return double.tryParse(s.substring(start, i));
  }

  late double? Function() expr;

  double? factor() {
    if (i >= s.length) return null;
    if (s[i] == '-') {
      i++;
      final f = factor();
      return f == null ? null : -f;
    }
    double? v;
    if (s[i] == '(') {
      i++;
      v = expr();
      if (v == null || i >= s.length || s[i] != ')') return null;
      i++;
    } else {
      v = number();
    }
    if (v == null) return null;
    while (i < s.length && s[i] == '%') {
      v = v! / 100;
      i++;
    }
    return v;
  }

  double? term() {
    var v = factor();
    while (v != null && i < s.length && (s[i] == '*' || s[i] == '/')) {
      final op = s[i++];
      final r = factor();
      if (r == null) return null;
      if (op == '/' && r == 0) return null;
      v = op == '*' ? v * r : v / r;
    }
    return v;
  }

  expr = () {
    var v = term();
    while (v != null && i < s.length && (s[i] == '+' || s[i] == '-')) {
      final op = s[i++];
      final r = term();
      if (r == null) return null;
      v = op == '+' ? v + r : v - r;
    }
    return v;
  };

  final r = expr();
  return i == s.length ? r : null;
}
