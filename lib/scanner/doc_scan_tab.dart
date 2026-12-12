// بخش «اسکنر سند»: گرفتن عکس، کشف لبه، برش و فیلتر با ML Kit گوگل؛
// فهرست صفحه‌ها، جابه‌جایی، چرخش، حذف و خروجی PDF/عکس در همین فایل.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:google_mlkit_document_scanner/google_mlkit_document_scanner.dart';

import '../utils/fa.dart';
import '../widgets/glass.dart';
import 'ocr_tab.dart';
import 'scan_common.dart';

/// اجرای اسکنر ML Kit (نسخه 0.4.0: یک فرمت با documentFormat)
Future<List<String>> runDocScanner(BuildContext context, int pageLimit) async {
  final scanner = DocumentScanner(
    options: DocumentScannerOptions(
      documentFormat: DocumentFormat.jpeg,
      mode: ScannerMode.full,
      pageLimit: pageLimit,
      isGalleryImport: true,
    ),
  );
  try {
    final result = await scanner.scanDocument();
    return result.images;
  } catch (_) {
    if (context.mounted) {
      scanSnack(context, 'اسکن انجام نشد یا لغو شد (به سرویس‌های گوگل نیاز دارد)');
    }
    return const [];
  } finally {
    try {
      await scanner.close();
    } catch (_) {}
  }
}

class DocScanTab extends StatefulWidget {
  const DocScanTab({super.key});

  @override
  State<DocScanTab> createState() => _DocScanTabState();
}

class _DocScanTabState extends State<DocScanTab> {
  final List<PageItem> _pages = [];
  bool _busy = false;

  Future<void> _scan() async {
    setState(() => _busy = true);
    final images = await runDocScanner(context, 30);
    if (!mounted) return;
    setState(() {
      _pages.addAll(images.map(PageItem.new));
      _busy = false;
    });
  }

  Future<void> _exportPdf() async {
    setState(() => _busy = true);
    try {
      final path = await buildPdfFile(_pages);
      await shareFiles([path]);
    } catch (e) {
      if (mounted) scanSnack(context, 'ساخت PDF ناموفق بود');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _ocr() {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => OcrResultPage(
          sources: [for (final p in _pages) OcrSource(p.path, p.rot)]),
    ));
  }

  Future<void> _clear() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('همه صفحه‌ها حذف شوند؟'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('انصراف')),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('حذف')),
        ],
      ),
    );
    if (ok == true && mounted) setState(_pages.clear);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final has = _pages.isNotEmpty && !_busy;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Column(children: [
        const ScanHint(Icons.document_scanner_outlined, 'اسکنر سند',
            'کشف لبه، صاف‌سازی و فیلتر خودکار؛ تا ۳۰ صفحه. ترتیب را با کشیدن عوض کن.',
            color: 0),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(
            child: FilledButton.icon(
              onPressed: _busy ? null : _scan,
              icon: const Icon(Icons.camera_alt_outlined),
              label: Text(_pages.isEmpty ? 'اسکن سند' : 'افزودن صفحه'),
            ),
          ),
          const SizedBox(width: 10),
          IconButton.filledTonal(
            tooltip: 'حذف همه',
            onPressed: has ? _clear : null,
            icon: const Icon(Icons.delete_sweep_outlined),
          ),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: has ? _exportPdf : null,
              icon: const Icon(Icons.picture_as_pdf_outlined),
              label: const Text('PDF'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton.icon(
              onPressed:
                  has ? () => shareFiles([for (final p in _pages) p.path]) : null,
              icon: const Icon(Icons.image_outlined),
              label: const Text('عکس‌ها'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: has ? _ocr : null,
              icon: const Icon(Icons.text_snippet_outlined),
              label: const Text('متن'),
            ),
          ),
        ]),
        if (_busy)
          const Padding(
            padding: EdgeInsets.only(top: 10),
            child: LinearProgressIndicator(),
          ),
        const SizedBox(height: 10),
        Expanded(
          child: _pages.isEmpty
              ? Center(
                  child: Text('هنوز صفحه‌ای اسکن نشده',
                      style: TextStyle(color: cs.onSurfaceVariant)))
              : ReorderableListView.builder(
                  padding: const EdgeInsets.only(bottom: 16),
                  itemCount: _pages.length,
                  onReorder: (a, b) => setState(() {
                    if (b > a) b--;
                    _pages.insert(b, _pages.removeAt(a));
                  }),
                  itemBuilder: (c, i) {
                    final p = _pages[i];
                    return Padding(
                      key: ValueKey(p.path),
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Glass(
                        padding: const EdgeInsets.all(8),
                        radius: 18,
                        child: Row(children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: SizedBox(
                              width: 52,
                              height: 64,
                              child: RotatedBox(
                                quarterTurns: p.rot,
                                // کوچک خوانده می‌شود تا حافظه کم مصرف شود
                                child: Image.file(File(p.path),
                                    cacheWidth: 160, fit: BoxFit.cover),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                              child: Text('صفحه ${faNum(i + 1)}',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w600))),
                          IconButton(
                            tooltip: 'چرخش',
                            icon: const Icon(Icons.rotate_right),
                            onPressed: () =>
                                setState(() => p.rot = (p.rot + 1) % 4),
                          ),
                          IconButton(
                            tooltip: 'حذف',
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () => setState(() => _pages.removeAt(i)),
                          ),
                          const Icon(Icons.drag_handle, size: 20),
                        ]),
                      ),
                    );
                  },
                ),
        ),
      ]),
    );
  }
}
