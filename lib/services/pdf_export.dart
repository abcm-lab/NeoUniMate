import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../models/models.dart';
import '../utils/fa.dart';

/// ساخت PDF فارسی (راست‌به‌چپ) از یک یادداشت و باز کردن پنجره ارسال
Future<void> exportNotePdf(String title, String body) async {
  final regular =
      pw.Font.ttf(await rootBundle.load('assets/fonts/Vazirmatn-Regular.ttf'));
  final bold =
      pw.Font.ttf(await rootBundle.load('assets/fonts/Vazirmatn-Bold.ttf'));
  final doc =
      pw.Document(theme: pw.ThemeData.withFont(base: regular, bold: bold));

  pw.Widget line(String l) {
    var t = l;
    var size = 12.0;
    var w = pw.FontWeight.normal;
    String? bullet; // نشانه اول خط، جدا چیده می‌شود تا سمت راست بماند
    if (t.startsWith('## ')) {
      t = t.substring(3);
      size = 15;
      w = pw.FontWeight.bold;
    } else if (t.startsWith('# ')) {
      t = t.substring(2);
      size = 18;
      w = pw.FontWeight.bold;
    } else if (t.startsWith('- [x] ') || t.startsWith('- [X] ')) {
      bullet = '•';
      t = '${t.substring(6)} (انجام شد)';
    } else if (t.startsWith('- [ ] ')) {
      bullet = '•';
      t = '${t.substring(6)} (انجام نشده)';
    } else if (t.startsWith('- ') || t.startsWith('* ')) {
      bullet = '•';
      t = t.substring(2);
    }
    final text = pw.Text(t.isEmpty ? ' ' : t,
        textDirection: pw.TextDirection.rtl,
        style: pw.TextStyle(fontSize: size, fontWeight: w, lineSpacing: 3));
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 4),
      child: bullet == null
          ? text
          : pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(bullet, style: pw.TextStyle(fontSize: size)),
                pw.SizedBox(width: 6),
                pw.Expanded(child: text),
              ],
            ),
    );
  }

  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    textDirection: pw.TextDirection.rtl,
    margin: const pw.EdgeInsets.all(36),
    footer: (ctx) => pw.Text(
        'NeoUniMate · ${jalaliShort(DateTime.now())} · ${ctx.pageNumber}',
        textDirection: pw.TextDirection.rtl,
        style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600)),
    build: (_) => [
      if (title.trim().isNotEmpty) ...[
        pw.Text(title.trim(),
            textDirection: pw.TextDirection.rtl,
            style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold)),
        pw.Divider(color: PdfColors.indigo200),
        pw.SizedBox(height: 6),
      ],
      ...body.split('\n').map(line),
    ],
  ));

  final bytes = await doc.save();
  final name = '${title.trim().isEmpty ? 'note' : title.trim()}.pdf'
      .replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
  await Share.shareXFiles(
      [XFile.fromData(bytes, name: name, mimeType: 'application/pdf')],
      fileNameOverrides: [name]);
}

/// خروجی PDF برنامه هفتگی (افقی، یک ردیف برای هر روز)
Future<void> exportSchedulePdf(String termName, List<SessionView> all) async {
  final regular =
      pw.Font.ttf(await rootBundle.load('assets/fonts/Vazirmatn-Regular.ttf'));
  final bold =
      pw.Font.ttf(await rootBundle.load('assets/fonts/Vazirmatn-Bold.ttf'));
  final doc =
      pw.Document(theme: pw.ThemeData.withFont(base: regular, bold: bold));
  const parity = ['', ' (فرد)', ' (زوج)'];
  final days = [
    for (var i = 0; i < 7; i++)
      if (all.any((s) => s.session.weekday == i)) i
  ];

  pw.Widget cell(SessionView s) {
    final c = PdfColor.fromInt(s.course.color);
    return pw.Container(
      margin: const pw.EdgeInsets.all(3),
      padding: const pw.EdgeInsets.all(6),
      decoration: pw.BoxDecoration(
        color: PdfColor(c.red, c.green, c.blue, .15),
        border: pw.Border(right: pw.BorderSide(color: c, width: 3)),
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
      ),
      child:
          pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
        pw.Text(s.course.name,
            textDirection: pw.TextDirection.rtl,
            style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11)),
        pw.Text(
            '${minutesToText(s.session.startMin)} تا ${minutesToText(s.session.endMin)}${parity[s.session.weekParity]}',
            textDirection: pw.TextDirection.rtl,
            style: const pw.TextStyle(fontSize: 9)),
        if (s.course.teacher?.isNotEmpty == true)
          pw.Text(s.course.teacher!,
              textDirection: pw.TextDirection.rtl,
              style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
      ]),
    );
  }

  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4.landscape,
    margin: const pw.EdgeInsets.all(28),
    textDirection: pw.TextDirection.rtl,
    build: (_) => [
      pw.Text('برنامه هفتگی · $termName',
          textDirection: pw.TextDirection.rtl,
          style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold)),
      pw.SizedBox(height: 10),
      if (days.isEmpty)
        pw.Text('کلاسی ثبت نشده', textDirection: pw.TextDirection.rtl),
      for (final d in days)
        pw.Container(
          margin: const pw.EdgeInsets.only(bottom: 6),
          padding: const pw.EdgeInsets.all(4),
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: PdfColors.grey300),
            borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
          ),
          child: pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.SizedBox(
                width: 70,
                child: pw.Padding(
                  padding: const pw.EdgeInsets.all(6),
                  child: pw.Text(weekDays[d],
                      textDirection: pw.TextDirection.rtl,
                      style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
                ),
              ),
              pw.Expanded(
                child: pw.Wrap(
                  children: all
                      .where((s) => s.session.weekday == d)
                      .map((s) => pw.SizedBox(width: 160, child: cell(s)))
                      .toList(),
                ),
              ),
            ],
          ),
        ),
      pw.SizedBox(height: 8),
      pw.Text('ساخته‌شده با NeoUniMate · ${jalaliShort(DateTime.now())}',
          textDirection: pw.TextDirection.rtl,
          style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600)),
    ],
  ));
  final bytes = await doc.save();
  const name = 'barname-haftegi.pdf';
  await Share.shareXFiles(
      [XFile.fromData(bytes, name: name, mimeType: 'application/pdf')],
      fileNameOverrides: [name]);
}
