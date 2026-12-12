// بخش «QR و بارکد»: خواندن با دوربین یا از گالری، باز کردن لینک،
// ذخیره در کلیپ‌ها و ساخت QR برای هر نوع (متن، لینک، وای‌فای و ...).
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../db/app_db.dart';
import '../models/models.dart' as m;
import '../widgets/glass.dart';
import 'scan_common.dart';

/// نوع محتوای خوانده‌شده
String qrKind(String v) {
  final l = v.trim().toLowerCase();
  if (l.startsWith('wifi:')) return 'وای‌فای';
  if (RegExp(r'^https?://').hasMatch(l)) return 'لینک';
  if (l.startsWith('mailto:')) return 'ایمیل';
  if (l.startsWith('tel:')) return 'تلفن';
  if (l.startsWith('smsto:') || l.startsWith('sms:')) return 'پیامک';
  if (l.startsWith('geo:')) return 'موقعیت';
  if (l.startsWith('begin:vcard')) return 'مخاطب';
  return 'متن';
}

IconData qrIcon(String kind) => switch (kind) {
      'وای‌فای' => Icons.wifi,
      'لینک' => Icons.link,
      'ایمیل' => Icons.email_outlined,
      'تلفن' => Icons.phone_outlined,
      'پیامک' => Icons.sms_outlined,
      'موقعیت' => Icons.place_outlined,
      'مخاطب' => Icons.contact_page_outlined,
      _ => Icons.notes,
    };

/// انواعی که با برنامه دیگر باز می‌شوند
bool _openable(String kind) =>
    const {'لینک', 'ایمیل', 'تلفن', 'پیامک', 'موقعیت'}.contains(kind);

class QrTab extends StatefulWidget {
  const QrTab({super.key});

  @override
  State<QrTab> createState() => _QrTabState();
}

class _QrTabState extends State<QrTab> {
  bool _make = false; // false = خواندن، true = ساخت

  @override
  Widget build(BuildContext context) => Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: SizedBox(
            width: double.infinity,
            child: SegmentedButton<bool>(
              segments: const [
                ButtonSegment(
                    value: false,
                    icon: Icon(Icons.qr_code_scanner),
                    label: Text('خواندن')),
                ButtonSegment(
                    value: true,
                    icon: Icon(Icons.qr_code_2),
                    label: Text('ساخت QR')),
              ],
              selected: {_make},
              onSelectionChanged: (s) => setState(() => _make = s.first),
            ),
          ),
        ),
        // فقط بخش انتخاب‌شده ساخته می‌شود؛ پس دوربین در «ساخت» خاموش است
        Expanded(child: _make ? const _QrCreate() : const _QrRead()),
      ]);
}

// ---------------------------- خواندن ----------------------------
class _QrRead extends StatefulWidget {
  const _QrRead();

  @override
  State<_QrRead> createState() => _QrReadState();
}

class _QrReadState extends State<_QrRead> {
  final _c = MobileScannerController(
      detectionSpeed: DetectionSpeed.noDuplicates);
  final List<String> _history = [];

  void _add(Iterable<Barcode> codes) {
    var added = false;
    for (final b in codes) {
      final v = b.rawValue;
      if (v == null || v.isEmpty || _history.contains(v)) continue;
      _history.insert(0, v);
      added = true;
    }
    if (added) {
      HapticFeedback.mediumImpact();
      setState(() {});
    }
  }

  Future<void> _fromGallery() async {
    final f = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (f == null) return;
    BarcodeCapture? cap;
    try {
      cap = await _c.analyzeImage(f.path);
    } catch (_) {}
    if (!mounted) return;
    if (cap == null || cap.barcodes.isEmpty) {
      scanSnack(context, 'کدی در این تصویر پیدا نشد');
      return;
    }
    _add(cap.barcodes);
  }

  Future<void> _saveClip(String v) async {
    await AppDb.instance.saveClip(m.Clip(text: v, created: DateTime.now()));
    if (mounted) scanSnack(context, 'در کلیپ‌ها ذخیره شد');
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: SizedBox(
          height: 280,
          child: Stack(children: [
            MobileScanner(
              controller: _c,
              onDetect: (cap) => _add(cap.barcodes),
              errorBuilder: (c, e, _) => Container(
                color: cs.surfaceContainerHighest,
                alignment: Alignment.center,
                padding: const EdgeInsets.all(16),
                child: const Text('دوربین در دسترس نیست؛ مجوز دوربین را بده یا از گالری بخوان.',
                    textAlign: TextAlign.center),
              ),
            ),
            // قاب راهنما
            Center(
              child: Container(
                width: 190,
                height: 190,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.white70, width: 2),
                ),
              ),
            ),
            PositionedDirectional(
              start: 10,
              top: 10,
              child: Column(children: [
                IconButton.filledTonal(
                    tooltip: 'چراغ‌قوه',
                    onPressed: _c.toggleTorch,
                    icon: const Icon(Icons.flashlight_on_outlined)),
                const SizedBox(height: 6),
                IconButton.filledTonal(
                    tooltip: 'تعویض دوربین',
                    onPressed: _c.switchCamera,
                    icon: const Icon(Icons.cameraswitch_outlined)),
              ]),
            ),
          ]),
        ),
      ),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: _fromGallery,
            icon: const Icon(Icons.photo_outlined),
            label: const Text('خواندن از گالری'),
          ),
        ),
        if (_history.isNotEmpty) ...[
          const SizedBox(width: 8),
          TextButton.icon(
            onPressed: () => setState(_history.clear),
            icon: const Icon(Icons.clear_all),
            label: const Text('پاک کردن'),
          ),
        ],
      ]),
      const SizedBox(height: 8),
      if (_history.isEmpty)
        Padding(
          padding: const EdgeInsets.all(16),
          child: Text('QR یا بارکد را جلوی دوربین بگیر.',
              textAlign: TextAlign.center,
              style: TextStyle(color: cs.onSurfaceVariant)),
        ),
      for (final v in _history) _resultCard(v),
    ]);
  }

  Widget _resultCard(String v) {
    final k = qrKind(v);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Glass(
        padding: const EdgeInsets.fromLTRB(12, 10, 6, 6),
        radius: 18,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            IconBadge(qrIcon(k), palette[1], size: 34),
            const SizedBox(width: 10),
            Text(k, style: const TextStyle(fontWeight: FontWeight.w700)),
          ]),
          const SizedBox(height: 6),
          SelectableText(v,
              maxLines: 4,
              textDirection: TextDirection.ltr,
              style: const TextStyle(fontSize: 13)),
          Wrap(alignment: WrapAlignment.end, children: [
            if (_openable(k))
              TextButton.icon(
                onPressed: () => openLink(context, v),
                icon: const Icon(Icons.open_in_new, size: 18),
                label: const Text('باز کردن'),
              ),
            IconButton(
              tooltip: 'کپی',
              icon: const Icon(Icons.copy, size: 20),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: v));
                scanSnack(context, 'کپی شد');
              },
            ),
            IconButton(
              tooltip: 'ذخیره در کلیپ‌ها',
              icon: const Icon(Icons.bookmark_add_outlined, size: 20),
              onPressed: () => _saveClip(v),
            ),
            IconButton(
              tooltip: 'اشتراک‌گذاری',
              icon: const Icon(Icons.share_outlined, size: 20),
              onPressed: () => shareText(v),
            ),
          ]),
        ]),
      ),
    );
  }
}

// ---------------------------- ساخت ----------------------------
enum QrType { text, url, wifi, email, phone, sms, geo, vcard }

const _typeNames = {
  QrType.text: 'متن',
  QrType.url: 'لینک',
  QrType.wifi: 'وای‌فای',
  QrType.email: 'ایمیل',
  QrType.phone: 'تلفن',
  QrType.sms: 'پیامک',
  QrType.geo: 'موقعیت',
  QrType.vcard: 'مخاطب',
};

const _fieldLabels = {
  QrType.text: ['متن'],
  QrType.url: ['آدرس'],
  QrType.wifi: ['نام شبکه', 'رمز عبور'],
  QrType.email: ['آدرس ایمیل', 'موضوع', 'متن پیام'],
  QrType.phone: ['شماره تلفن'],
  QrType.sms: ['شماره تلفن', 'متن پیام'],
  QrType.geo: ['عرض جغرافیایی', 'طول جغرافیایی'],
  QrType.vcard: ['نام', 'تلفن', 'ایمیل'],
};

// نویسه‌های خاص در QR وای‌فای باید با \ گریز داده شوند
String _wifiEsc(String s) =>
    s.replaceAllMapped(RegExp(r'([\\;,:"])'), (m) => '\\${m[1]}');

class _QrCreate extends StatefulWidget {
  const _QrCreate();

  @override
  State<_QrCreate> createState() => _QrCreateState();
}

class _QrCreateState extends State<_QrCreate> {
  QrType _type = QrType.text;
  final _f = List.generate(3, (_) => TextEditingController());
  String _sec = 'WPA'; // WPA، WEP یا nopass
  bool _hidden = false;

  /// متن نهایی داخل QR بر اساس نوع
  String get _data {
    final a = _f[0].text.trim(), b = _f[1].text.trim(), c = _f[2].text.trim();
    switch (_type) {
      case QrType.text:
        return _f[0].text;
      case QrType.url:
        if (a.isEmpty) return '';
        return RegExp(r'^[a-zA-Z][a-zA-Z0-9+.-]*:').hasMatch(a)
            ? a
            : 'https://$a';
      case QrType.wifi:
        if (a.isEmpty) return '';
        final pass = _sec == 'nopass' ? '' : 'P:${_wifiEsc(_f[1].text)};';
        return 'WIFI:T:$_sec;S:${_wifiEsc(_f[0].text)};$pass'
            '${_hidden ? 'H:true;' : ''};';
      case QrType.email:
        if (a.isEmpty) return '';
        final q = [
          if (b.isNotEmpty) 'subject=${Uri.encodeComponent(b)}',
          if (c.isNotEmpty) 'body=${Uri.encodeComponent(c)}',
        ].join('&');
        return 'mailto:$a${q.isEmpty ? '' : '?$q'}';
      case QrType.phone:
        return a.isEmpty ? '' : 'tel:$a';
      case QrType.sms:
        return a.isEmpty ? '' : 'SMSTO:$a:${_f[1].text}';
      case QrType.geo:
        return a.isEmpty || b.isEmpty ? '' : 'geo:$a,$b';
      case QrType.vcard:
        if (a.isEmpty) return '';
        return 'BEGIN:VCARD\nVERSION:3.0\nFN:$a\n'
            '${b.isEmpty ? '' : 'TEL:$b\n'}${c.isEmpty ? '' : 'EMAIL:$c\n'}'
            'END:VCARD';
    }
  }

  /// ساخت عکس PNG با حاشیه سفید برای اشتراک
  Future<String> _png(String data) async {
    const size = 1024.0, pad = 96.0, full = size + 2 * pad;
    final painter = QrPainter(
      data: data,
      version: QrVersions.auto,
      errorCorrectionLevel: QrErrorCorrectLevel.M,
    );
    final rec = ui.PictureRecorder();
    final canvas = Canvas(rec);
    canvas.drawRect(const Rect.fromLTWH(0, 0, full, full),
        Paint()..color = Colors.white);
    canvas.translate(pad, pad);
    painter.paint(canvas, const Size(size, size));
    final img = await rec.endRecording().toImage(full.toInt(), full.toInt());
    final bd = await img.toByteData(format: ui.ImageByteFormat.png);
    img.dispose();
    final f = File(
        '${Directory.systemTemp.path}/qr_${DateTime.now().millisecondsSinceEpoch}.png');
    await f.writeAsBytes(bd!.buffer.asUint8List());
    return f.path;
  }

  @override
  void dispose() {
    for (final c in _f) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final labels = _fieldLabels[_type]!;
    return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
      Wrap(spacing: 8, runSpacing: 4, children: [
        for (final t in QrType.values)
          ChoiceChip(
            label: Text(_typeNames[t]!),
            selected: _type == t,
            onSelected: (_) => setState(() {
              _type = t;
              for (final c in _f) {
                c.clear();
              }
            }),
          ),
      ]),
      const SizedBox(height: 12),
      Glass(
        padding: const EdgeInsets.all(14),
        child: Column(children: [
          for (var i = 0; i < labels.length; i++)
            Padding(
              padding: EdgeInsets.only(bottom: i == labels.length - 1 ? 0 : 10),
              child: TextField(
                controller: _f[i],
                onChanged: (_) => setState(() {}),
                minLines: 1,
                maxLines: _type == QrType.text ? 5 : 1,
                textDirection:
                    _type == QrType.text ? null : TextDirection.ltr,
                obscureText: _type == QrType.wifi && i == 1,
                keyboardType: switch (_type) {
                  QrType.phone || QrType.sms when i == 0 =>
                    TextInputType.phone,
                  QrType.email when i == 0 => TextInputType.emailAddress,
                  QrType.url => TextInputType.url,
                  QrType.geo => const TextInputType.numberWithOptions(
                      decimal: true, signed: true),
                  _ => TextInputType.text,
                },
                decoration: InputDecoration(labelText: labels[i]),
              ),
            ),
          if (_type == QrType.wifi) ...[
            const SizedBox(height: 12),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'WPA', label: Text('WPA/WPA2')),
                ButtonSegment(value: 'WEP', label: Text('WEP')),
                ButtonSegment(value: 'nopass', label: Text('بدون رمز')),
              ],
              selected: {_sec},
              onSelectionChanged: (s) => setState(() => _sec = s.first),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('شبکه مخفی'),
              value: _hidden,
              onChanged: (v) => setState(() => _hidden = v),
            ),
          ],
        ]),
      ),
      const SizedBox(height: 16),
      if (data.isNotEmpty) ...[
        Center(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: QrImageView(
              data: data,
              size: 230,
              padding: const EdgeInsets.all(16),
              backgroundColor: Colors.white,
              errorCorrectionLevel: QrErrorCorrectLevel.M,
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: data));
                scanSnack(context, 'کپی شد');
              },
              icon: const Icon(Icons.copy),
              label: const Text('کپی متن'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: FilledButton.icon(
              onPressed: () async {
                try {
                  await shareFiles([await _png(data)]);
                } catch (_) {
                  if (context.mounted) {
                    scanSnack(context, 'ساخت تصویر ناموفق بود');
                  }
                }
              },
              icon: const Icon(Icons.share),
              label: const Text('اشتراک تصویر'),
            ),
          ),
        ]),
      ] else
        Text('فیلدها را پر کن تا QR ساخته شود.',
            textAlign: TextAlign.center,
            style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant)),
    ]);
  }
}
