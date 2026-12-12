// ابزار QR قدیمی به بخش «QR و بارکد» اسکنر سه‌بخشی منتقل شد.
// این کلاس فقط برای سازگاری با جاهایی که هنوز QrScreen را صدا می‌زنند مانده است.
import 'package:flutter/material.dart';

import '../scanner/scanner_screen.dart';

class QrScreen extends StatelessWidget {
  const QrScreen({super.key});

  @override
  Widget build(BuildContext context) => const ScannerScreen(initialTab: 2);
}
