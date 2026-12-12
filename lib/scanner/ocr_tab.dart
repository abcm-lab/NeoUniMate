// بخش «OCR»: خواندن متن فارسی چاپی، کاملاً آفلاین با مدل ketab-ocr.
// مدل (حدود ۲۳ مگابایت) فقط وقتی لازم شد بار می‌شود و با خروج از تب OCR
// آزاد می‌شود تا روی گوشی ۳ گیگ حافظه آزاد بماند.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../utils/fa.dart';
import '../widgets/glass.dart';
import 'doc_scan_tab.dart' show runDocScanner;
import 'ocr/image_decode.dart';
import 'ocr/image_ops.dart' show rotateQuarter;
import 'ocr/ketab_engine.dart';
import 'scan_common.dart';

class OcrSource {
  const OcrSource(this.path, this.rot);
  final String path;
  final int rot; // تعداد ربع‌دور ساعتگرد
}

/// نگه‌دارنده مدل: بارگذاری تنبل، آزادسازی وقتی دیگر کسی لازمش ندارد
class OcrService {
  OcrService._();
  static final instance = OcrService._();

  Future<KetabOcr>? _engine;
  int _users = 0; // تب OCR و صفحه نتیجه هر کدام یک «کاربر» حساب می‌شوند

  void hold() => _users++;

  /// یک کاربر رفت؛ اگر هیچ‌کس نماند، مدل آزاد می‌شود.
  void drop() {
    _users = _users > 0 ? _users - 1 : 0;
    if (_users == 0) _release();
  }

  Future<KetabOcr> engine() =>
      _engine ??= KetabOcr.load().catchError((Object e) {
        _engine = null;
        throw e;
      });

  void _release() {
    final f = _engine;
    _engine = null;
    f?.then((e) => e.dispose(), onError: (_) {});
  }

  /// آیا فایل مدل داخل برنامه هست؟ (فقط فهرست assetها خوانده می‌شود، نه خود مدل)
  static Future<bool> modelPresent() async {
    try {
      final m = await AssetManifest.loadFromAssetBundle(rootBundle);
      return m.listAssets().contains(KetabOcr.defaultAsset);
    } catch (_) {
      return false;
    }
  }
}

const _modelMissing =
    'مدل OCR داخل این نسخه نیست. نسخه ساخته‌شده در GitHub Actions آن را دارد.';

class OcrTab extends StatefulWidget {
  const OcrTab({super.key});

  @override
  State<OcrTab> createState() => _OcrTabState();
}

class _OcrTabState extends State<OcrTab> {
  bool? _hasModel;

  @override
  void initState() {
    super.initState();
    OcrService.instance.hold();
    OcrService.modelPresent().then((v) {
      if (mounted) setState(() => _hasModel = v);
    });
  }

  @override
  void dispose() {
    // خروج از تب OCR: آزاد کردن مدل
    OcrService.instance.drop();
    super.dispose();
  }

  void _open(List<OcrSource> s) {
    if (s.isEmpty) return;
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => OcrResultPage(sources: s)));
  }

  Future<void> _scan() async {
    final images = await runDocScanner(context, 10);
    if (!mounted) return;
    _open([for (final p in images) OcrSource(p, 0)]);
  }

  Future<void> _gallery() async {
    final f = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (f == null || !mounted) return;
    _open([OcrSource(f.path, 0)]);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final ready = _hasModel == true;
    return ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 24), children: [
      const ScanHint(Icons.text_snippet_outlined, 'OCR فارسی آفلاین',
          'متن چاپی فارسی، یک ستون در هر صفحه. دست‌نویس پشتیبانی نمی‌شود.',
          color: 5),
      const SizedBox(height: 14),
      Glass(
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          Icon(
              _hasModel == null
                  ? Icons.hourglass_empty
                  : ready
                      ? Icons.check_circle_outline
                      : Icons.error_outline,
              color: ready ? palette[2] : cs.onSurfaceVariant),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              _hasModel == null
                  ? 'بررسی مدل…'
                  : ready
                      ? 'موتور: ketab-ocr (روی خود گوشی)'
                      : _modelMissing,
              style: const TextStyle(fontSize: 13, height: 1.5),
            ),
          ),
        ]),
      ),
      const SizedBox(height: 14),
      FilledButton.icon(
        onPressed: ready ? _scan : null,
        icon: const Icon(Icons.document_scanner_outlined),
        label: const Text('اسکن و خواندن متن'),
      ),
      const SizedBox(height: 10),
      OutlinedButton.icon(
        onPressed: ready ? _gallery : null,
        icon: const Icon(Icons.photo_outlined),
        label: const Text('انتخاب عکس از گالری'),
      ),
      const SizedBox(height: 16),
      Text(
        'نکته: عکس کج را اول در بخش «سند» بچرخان. نتیجه با درصد اطمینان و جعبه هر خط نشان داده می‌شود.',
        style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant, height: 1.6),
      ),
      const SizedBox(height: 8),
      Text('مدل: ketab-ocr، مجوز Apache-2.0',
          style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
    ]);
  }
}

/// صفحه نتیجه: متن، اطمینان، و نمای جعبه‌های متن روی عکس
class OcrResultPage extends StatefulWidget {
  const OcrResultPage({super.key, required this.sources});
  final List<OcrSource> sources;

  @override
  State<OcrResultPage> createState() => _OcrResultPageState();
}

class _OcrResultPageState extends State<OcrResultPage> {
  final List<PageOcrResult> _results = [];
  String _status = 'در حال بارگذاری مدل…';
  double? _progress;
  String? _error;
  bool _done = false;
  String _stats = '';
  bool _boxes = false; // نمای جعبه‌ها

  String get _text =>
      _results.map((r) => r.text).where((t) => t.isNotEmpty).join('\n\n');

  @override
  void initState() {
    super.initState();
    OcrService.instance.hold();
    _run();
  }

  @override
  void dispose() {
    OcrService.instance.drop();
    super.dispose();
  }

  String _friendly(Object e) {
    final m = e.toString();
    if (m.contains('Unable to load asset') ||
        m.contains('assets/models') ||
        m.contains('model-missing')) {
      return _modelMissing;
    }
    return 'خواندن متن ناموفق بود.\n$m';
  }

  Future<void> _run() async {
    try {
      final engine = await OcrService.instance.engine();
      final n = widget.sources.length;
      var confSum = 0.0, lines = 0, ms = 0, withText = 0;
      for (var i = 0; i < n; i++) {
        if (!mounted) return;
        setState(() {
          _status = 'صفحه ${faNum(i + 1)} از ${faNum(n)}';
          _progress = null;
        });
        final s = widget.sources[i];
        var page = await decodeGray(await File(s.path).readAsBytes());
        page = rotateQuarter(page, s.rot);
        final r = await engine.recognizePage(page, onProgress: (d, t) {
          if (!mounted) return;
          setState(() {
            _status =
                'صفحه ${faNum(i + 1)} از ${faNum(n)}، خط ${faNum(d)} از ${faNum(t)}';
            _progress = t == 0 ? null : d / t;
          });
        });
        _results.add(r);
        lines += r.lines;
        ms += r.milliseconds;
        if (r.text.isNotEmpty) {
          confSum += r.confidence;
          withText++;
        }
      }
      if (!mounted) return;
      final conf = withText == 0 ? 0 : (100 * confSum / withText).round();
      setState(() {
        _done = true;
        _progress = 1;
        _stats =
            'اطمینان ${faNum(conf)}٪ · ${faNum(lines)} خط · ${faNum((ms / 1000).toStringAsFixed(1))} ثانیه';
      });
    } catch (e) {
      if (mounted) setState(() => _error = _friendly(e));
    }
  }

  Future<void> _shareTxt() async {
    final f = File(
        '${Directory.systemTemp.path}/ocr_${DateTime.now().millisecondsSinceEpoch}.txt');
    await f.writeAsString(_text);
    await shareFiles([f.path]);
  }

  Widget _boxesView() => ListView.separated(
        itemCount: _results.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (c, i) => _PageBoxes(
            source: widget.sources[i], result: _results[i]),
      );

  @override
  Widget build(BuildContext context) {
    final text = _text;
    return Scaffold(
      appBar: AppBar(
        title: const Text('متن استخراج‌شده'),
        actions: [
          if (_done && _results.isNotEmpty)
            IconButton(
              tooltip: _boxes ? 'نمای متن' : 'جعبه‌های متن',
              icon: Icon(_boxes ? Icons.notes : Icons.crop_free),
              onPressed: () => setState(() => _boxes = !_boxes),
            ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: _error != null
              ? Center(child: Text(_error!, textAlign: TextAlign.center))
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                      if (!_done) LinearProgressIndicator(value: _progress),
                      const SizedBox(height: 8),
                      Text(_done ? _stats : _status,
                          textAlign: TextAlign.center),
                      const SizedBox(height: 8),
                      Expanded(
                        child: _boxes
                            ? _boxesView()
                            : Glass(
                                padding: const EdgeInsets.all(14),
                                child: SingleChildScrollView(
                                  child: SizedBox(
                                    width: double.infinity,
                                    child: SelectableText(
                                      text.isEmpty && _done
                                          ? 'متنی پیدا نشد.'
                                          : text,
                                      textDirection: TextDirection.rtl,
                                      style: const TextStyle(
                                          fontSize: 17, height: 1.8),
                                    ),
                                  ),
                                ),
                              ),
                      ),
                      const SizedBox(height: 10),
                      Row(children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: text.isEmpty
                                ? null
                                : () {
                                    Clipboard.setData(
                                        ClipboardData(text: text));
                                    scanSnack(context, 'کپی شد');
                                  },
                            icon: const Icon(Icons.copy),
                            label: const Text('کپی'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: text.isEmpty ? null : _shareTxt,
                            icon: const Icon(Icons.share),
                            label: const Text('فایل متنی'),
                          ),
                        ),
                      ]),
                    ]),
        ),
      ),
    );
  }
}

/// عکس صفحه با جعبه هر خط؛ رنگ جعبه = اطمینان (سبز خوب، نارنجی متوسط، قرمز ضعیف)
class _PageBoxes extends StatelessWidget {
  const _PageBoxes({required this.source, required this.result});
  final OcrSource source;
  final PageOcrResult result;

  static Color _c(double conf) => conf >= .85
      ? palette[2]
      : conf >= .6
          ? palette[6]
          : palette[8];

  @override
  Widget build(BuildContext context) {
    final w = result.width, h = result.height;
    if (w == 0 || h == 0) return const SizedBox.shrink();
    return Glass(
      padding: const EdgeInsets.all(8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        AspectRatio(
          aspectRatio: w / h,
          child: LayoutBuilder(builder: (c, box) {
            final sx = box.maxWidth / w, sy = box.maxHeight / h;
            return Stack(children: [
              Positioned.fill(
                child: RotatedBox(
                  quarterTurns: source.rot,
                  child: Image.file(File(source.path),
                      cacheWidth: 900, fit: BoxFit.fill),
                ),
              ),
              for (final l in result.items)
                Positioned(
                  left: l.box[0] * sx,
                  top: l.box[1] * sy,
                  width: (l.box[2] - l.box[0]) * sx,
                  height: (l.box[3] - l.box[1]) * sy,
                  child: Tooltip(
                    message:
                        '${l.text}\n${faNum((l.confidence * 100).round())}٪',
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        border: Border.all(color: _c(l.confidence), width: 1.5),
                        color: _c(l.confidence).withOpacity(.10),
                      ),
                    ),
                  ),
                ),
            ]);
          }),
        ),
        const SizedBox(height: 8),
        for (final l in result.items)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(children: [
              Container(
                width: 44,
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(vertical: 2),
                decoration: BoxDecoration(
                  color: _c(l.confidence).withOpacity(.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text('${faNum((l.confidence * 100).round())}٪',
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: _c(l.confidence))),
              ),
              const SizedBox(width: 8),
              Expanded(
                  child: Text(l.text,
                      textDirection: TextDirection.rtl,
                      style: const TextStyle(fontSize: 14))),
            ]),
          ),
      ]),
    );
  }
}
