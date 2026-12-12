// اسکنر سه‌بخشی (نقطه ۱۵ ماکاپ): اسکنر سند / OCR / QR و بارکد.
// فقط تب انتخاب‌شده ساخته می‌شود: دوربین و مدل OCR در تب‌های دیگر خاموش‌اند.
import 'package:flutter/material.dart';

import 'doc_scan_tab.dart';
import 'ocr_tab.dart';
import 'qr_tab.dart';

class ScannerScreen extends StatefulWidget {
  /// ۰ = سند، ۱ = OCR، ۲ = QR و بارکد
  const ScannerScreen({super.key, this.initialTab = 0});
  final int initialTab;

  @override
  State<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends State<ScannerScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tc = TabController(
      length: 3, vsync: this, initialIndex: widget.initialTab.clamp(0, 2));

  @override
  void initState() {
    super.initState();
    _tc.addListener(() {
      if (!_tc.indexIsChanging) setState(() {});
    });
  }

  @override
  void dispose() {
    _tc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final i = _tc.index;
    return Scaffold(
      appBar: AppBar(
        title: const Text('اسکنر'),
        bottom: TabBar(
          controller: _tc,
          tabs: const [
            Tab(icon: Icon(Icons.document_scanner_outlined), text: 'سند'),
            Tab(icon: Icon(Icons.text_snippet_outlined), text: 'OCR'),
            Tab(icon: Icon(Icons.qr_code_scanner), text: 'QR و بارکد'),
          ],
        ),
      ),
      body: SafeArea(
        top: false,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: KeyedSubtree(
            key: ValueKey(i),
            child: switch (i) {
              0 => const DocScanTab(),
              1 => const OcrTab(),
              _ => const QrTab(),
            },
          ),
        ),
      ),
    );
  }
}
