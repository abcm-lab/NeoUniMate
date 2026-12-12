import 'package:flutter/material.dart';
import 'package:shamsi_date/shamsi_date.dart';

import '../utils/fa.dart';

/// انتخاب‌گر تاریخ شمسی (به جای تقویم میلادی پیش‌فرض اندروید)
Future<DateTime?> showJalaliDatePicker(BuildContext context,
    {DateTime? initial}) {
  return showDialog<DateTime>(
    context: context,
    builder: (_) => _JalaliDialog(initial: initial ?? DateTime.now()),
  );
}

/// تاریخ شمسی + ساعت
Future<DateTime?> pickJalaliDateTime(
    BuildContext context, DateTime initial) async {
  final d = await showJalaliDatePicker(context, initial: initial);
  if (d == null || !context.mounted) return null;
  final t = await showTimePicker(
      context: context, initialTime: TimeOfDay.fromDateTime(initial));
  final time = t ?? TimeOfDay.fromDateTime(initial);
  return DateTime(d.year, d.month, d.day, time.hour, time.minute);
}

class _JalaliDialog extends StatefulWidget {
  final DateTime initial;
  const _JalaliDialog({required this.initial});

  @override
  State<_JalaliDialog> createState() => _JalaliDialogState();
}

class _JalaliDialogState extends State<_JalaliDialog> {
  late Jalali selected = Jalali.fromDateTime(widget.initial);
  late Jalali month = Jalali(selected.year, selected.month, 1);
  final today = Jalali.now();

  void _shift(int delta) {
    var y = month.year, m = month.month + delta;
    if (m > 12) {
      m = 1;
      y++;
    } else if (m < 1) {
      m = 12;
      y--;
    }
    setState(() => month = Jalali(y, m, 1));
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final offset = month.weekDay - 1; // شنبه = ۰
    final days = month.monthLength;
    const heads = ['ش', 'ی', 'د', 'س', 'چ', 'پ', 'ج'];

    return Dialog(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          // تاریخ انتخاب‌شده
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(
                '${selected.formatter.wN} ${faNum(selected.day)} ${selected.formatter.mN}',
                style:
                    const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
          ),
          const SizedBox(height: 8),
          Row(children: [
            IconButton(
                onPressed: () => _shift(-1),
                icon: const Icon(Icons.chevron_right)),
            Expanded(
              child: Text('${month.formatter.mN} ${faNum(month.year)}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
            IconButton(
                onPressed: () => _shift(1),
                icon: const Icon(Icons.chevron_left)),
          ]),
          Row(
              children: heads
                  .map((h) => Expanded(
                      child: Center(
                          child: Text(h,
                              style: TextStyle(color: cs.onSurfaceVariant)))))
                  .toList()),
          const SizedBox(height: 6),
          GridView.count(
            crossAxisCount: 7,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            children: List.generate(offset + days, (i) {
              if (i < offset) return const SizedBox();
              final d = i - offset + 1;
              final j = Jalali(month.year, month.month, d);
              final isSel = j == selected;
              final isToday = j == today;
              return InkWell(
                customBorder: const CircleBorder(),
                onTap: () => setState(() => selected = j),
                child: Container(
                  margin: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isSel ? cs.primary : null,
                    border: isToday && !isSel
                        ? Border.all(color: cs.primary)
                        : null,
                  ),
                  alignment: Alignment.center,
                  child: Text(faNum(d),
                      style: TextStyle(
                          color: isSel
                              ? cs.onPrimary
                              : (i % 7 == 6 ? Colors.red : null),
                          fontWeight: isSel ? FontWeight.w700 : null)),
                ),
              );
            }),
          ),
          const SizedBox(height: 8),
          Row(children: [
            TextButton(
                onPressed: () => setState(() {
                      selected = today;
                      month = Jalali(today.year, today.month, 1);
                    }),
                child: const Text('امروز')),
            const Spacer(),
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('انصراف')),
            FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size(80, 44)),
                onPressed: () => Navigator.pop(context, selected.toDateTime()),
                child: const Text('تأیید')),
          ]),
        ]),
      ),
    );
  }
}
