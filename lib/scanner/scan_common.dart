// ابزارهای مشترک اسکنر: پیام کوتاه، اشتراک‌گذاری، ساخت PDF و باز کردن لینک
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../widgets/glass.dart';

void scanSnack(BuildContext c, String m) {
  if (!c.mounted) return;
  ScaffoldMessenger.of(c).showSnackBar(
      SnackBar(content: Text(m), duration: const Duration(seconds: 3)));
}

Future<void> shareFiles(List<String> paths, {String? text}) =>
    Share.shareXFiles([for (final p in paths) XFile(p)], text: text);

Future<void> shareText(String text) => Share.share(text);

/// باز کردن لینک در مرورگر یا برنامه مربوط (تلفن، ایمیل، نقشه)
Future<void> openLink(BuildContext context, String value) async {
  var v = value.trim();
  if (v.toLowerCase().startsWith('smsto:')) {
    // SMSTO:شماره:متن → sms:شماره
    final parts = v.split(':');
    v = 'sms:${parts.length > 1 ? parts[1] : ''}';
  }
  final uri = Uri.tryParse(v);
  var ok = false;
  if (uri != null && uri.scheme.isNotEmpty) {
    try {
      ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      ok = false;
    }
  }
  if (!ok && context.mounted) scanSnack(context, 'برنامه‌ای برای باز کردن پیدا نشد');
}

/// یک صفحه اسکن‌شده: مسیر عکس + تعداد چرخش ربع‌دور ساعتگرد
class PageItem {
  PageItem(this.path);
  final String path;
  int rot = 0; // ۰ تا ۳
}

/// ساخت PDF با بسته pdf: عکس JPEG بدون رمزگشایی داخل صفحه می‌رود (کم‌حافظه)
/// و چرخش با /Rotate صفحه انجام می‌شود. ضلع بلند هر صفحه = A4 (۸۴۲ پوینت).
Future<String> buildPdfFile(List<PageItem> pages) async {
  final doc = PdfDocument();
  for (final p in pages) {
    final Uint8List bytes = await File(p.path).readAsBytes();
    final img = PdfImage.jpeg(doc, image: bytes);
    final iw = img.width.toDouble(), ih = img.height.toDouble();
    final s = 842 / (iw > ih ? iw : ih);
    final w = iw * s, h = ih * s;
    final page = PdfPage(doc,
        pageFormat: PdfPageFormat(w, h),
        rotate: PdfPageRotation.values[p.rot % 4]);
    page.getGraphics().drawImage(img, 0, 0, w, h);
  }
  final out = File(
      '${Directory.systemTemp.path}/scan_${DateTime.now().millisecondsSinceEpoch}.pdf');
  await out.writeAsBytes(await doc.save());
  return out.path;
}

/// کارت توضیح کوتاه بالای هر بخش
class ScanHint extends StatelessWidget {
  const ScanHint(this.icon, this.title, this.text, {super.key, this.color = 1});
  final IconData icon;
  final String title, text;
  final int color;

  @override
  Widget build(BuildContext context) => Glass(
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          IconBadge(icon, palette[color], size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title,
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(text,
                  style: TextStyle(
                      fontSize: 12.5,
                      height: 1.5,
                      color: Theme.of(context).colorScheme.onSurfaceVariant)),
            ]),
          ),
        ]),
      );
}
