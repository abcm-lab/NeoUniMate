import 'package:flutter/material.dart';
import 'package:shamsi_date/shamsi_date.dart';

import '../utils/fa.dart';
import '../widgets/jalali_picker.dart';

/// ابزار تاریخ: تبدیل شمسی/میلادی، فاصله دو تاریخ، افزودن روز
class DateToolsScreen extends StatefulWidget {
  const DateToolsScreen({super.key});

  @override
  State<DateToolsScreen> createState() => _DateToolsScreenState();
}

class _DateToolsScreenState extends State<DateToolsScreen> {
  DateTime a = DateTime.now();
  DateTime b = DateTime.now().add(const Duration(days: 30));
  final addDays = TextEditingController(text: '10');
  // تبدیل میلادی به شمسی
  final gy = TextEditingController(text: '${DateTime.now().year}');
  final gm = TextEditingController(text: '${DateTime.now().month}');
  final gd = TextEditingController(text: '${DateTime.now().day}');

  String _greg(DateTime d) => faNum(
      '${d.year}/${d.month.toString().padLeft(2, '0')}/${d.day.toString().padLeft(2, '0')}');

  String get _g2j {
    final y = int.tryParse(gy.text),
        m = int.tryParse(gm.text),
        d = int.tryParse(gd.text);
    if (y == null ||
        m == null ||
        d == null ||
        m < 1 ||
        m > 12 ||
        d < 1 ||
        d > 31) {
      return '—';
    }
    try {
      return jalaliLong(DateTime(y, m, d));
    } catch (_) {
      return '—';
    }
  }

  Future<void> _pick(DateTime v, void Function(DateTime) set) async {
    final d = await showJalaliDatePicker(context, initial: v);
    if (d != null) setState(() => set(d));
  }

  @override
  Widget build(BuildContext context) {
    final diff = DateTime(b.year, b.month, b.day)
        .difference(DateTime(a.year, a.month, a.day))
        .inDays;
    final n = int.tryParse(addDays.text) ?? 0;
    final added = a.add(Duration(days: n));
    final ja = Jalali.fromDateTime(a);
    return Scaffold(
      appBar: AppBar(title: const Text('ابزار تاریخ')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _card('شمسی ← میلادی', [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.event),
              title: Text(jalaliLong(a)),
              subtitle:
                  Text('میلادی: ${_greg(a)} • روز ${faNum(ja.dayOfYear)}م سال'),
              trailing: const Icon(Icons.edit_calendar),
              onTap: () => _pick(a, (d) => a = d),
            ),
          ]),
          _card('میلادی ← شمسی', [
            Directionality(
              textDirection: TextDirection.ltr,
              child: Row(children: [
                _num(gy, 'سال'),
                const SizedBox(width: 8),
                _num(gm, 'ماه'),
                const SizedBox(width: 8),
                _num(gd, 'روز'),
              ]),
            ),
            const SizedBox(height: 10),
            Text(_g2j,
                style:
                    const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          ]),
          _card('فاصله دو تاریخ', [
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('از'),
              trailing: Text(jalaliShort(a)),
              onTap: () => _pick(a, (d) => a = d),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('تا'),
              trailing: Text(jalaliShort(b)),
              onTap: () => _pick(b, (d) => b = d),
            ),
            Text(
                '${faNum(diff.abs())} روز'
                '${diff.abs() >= 7 ? ' (حدود ${faNum((diff.abs() / 7).toStringAsFixed(1))} هفته)' : ''}',
                style:
                    const TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
          ]),
          _card('افزودن روز به تاریخ «از»', [
            TextField(
              controller: addDays,
              keyboardType: const TextInputType.numberWithOptions(signed: true),
              onChanged: (_) => setState(() {}),
              decoration:
                  const InputDecoration(labelText: 'تعداد روز (منفی = قبل)'),
            ),
            const SizedBox(height: 10),
            Text(jalaliLong(added),
                style:
                    const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          ]),
        ],
      ),
    );
  }

  Widget _num(TextEditingController c, String label) => Expanded(
        child: TextField(
          controller: c,
          keyboardType: TextInputType.number,
          textAlign: TextAlign.center,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(labelText: label),
        ),
      );

  Widget _card(String title, List<Widget> children) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              ...children,
            ],
          ),
        ),
      );
}
