// موتور OCR فارسی آفلاین با مدل ketab-ocr (ONNX).
// مسیر کار: صفحه ← پیدا کردن خط‌ها (Dart خالص، در isolate جدا) ← مدل خط‌به‌خط
// (ONNX Runtime) ← رمزگشایی CTC ← ترتیب خواندن.
// سازگار با بسته onnxruntime نسخه 1.4.1 (OrtSession.fromBuffer و runAsync).
import 'dart:convert';
import 'dart:io' show Platform;
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:onnxruntime/onnxruntime.dart';

import 'image_ops.dart';
import 'ketab_core.dart';
import 'line_finder.dart';
import 'onnx_meta.dart';

/// نتیجه یک خط: متن، اطمینان مدل (۰ تا ۱) و جعبه خط در صفحه
class OcrLine {
  OcrLine(this.text, this.confidence, this.box);
  final String text;
  final double confidence;
  final List<int> box; // x0, y0, x1, y1 در مختصات تصویر صفحه
}

class PageOcrResult {
  PageOcrResult(this.text, this.confidence, this.lines, this.milliseconds,
      {this.items = const [], this.width = 0, this.height = 0});
  final String text; // خط‌ها با "\n"، از بالا به پایین
  final double confidence; // میانگین اطمینان حروف، ۰ تا ۱
  final int lines;
  final int milliseconds;
  final List<OcrLine> items; // برای نمایش جعبه‌های متن
  final int width, height; // اندازه تصویر صفحه‌ای که جعبه‌ها روی آن هستند
}

class KetabOcr {
  KetabOcr._(this._session, this.alphabet, this.lineHeight, this.version);

  final OrtSession _session;
  final List<String> alphabet;
  final int lineHeight;
  final String version;

  static const defaultAsset = 'assets/models/ketab_ocr.onnx';

  /// مدل را از asset برنامه بار می‌کند (داخل برنامه است، پس آفلاین کار می‌کند).
  static Future<KetabOcr> load({String asset = defaultAsset, int? threads}) async {
    final data = await rootBundle.load(asset);
    var bytes =
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    if (bytes.length < 1024 * 1024) {
      throw StateError('model-missing');
    }
    final meta = readOnnxMetadata(bytes);
    final alpha = meta['alphabet'];
    if (alpha == null) {
      throw StateError('This ONNX file has no ketab-ocr metadata (alphabet).');
    }
    final alphabet = (jsonDecode(alpha) as List).cast<String>();
    final lineHeight = int.tryParse(meta['line_height'] ?? '') ?? 48;
    OrtEnv.instance.init();
    // گوشی ۳ گیگ: حداکثر ۴ رشته
    final options = OrtSessionOptions()
      ..setIntraOpNumThreads(
          threads ?? math.min(4, Platform.numberOfProcessors));
    final session = OrtSession.fromBuffer(bytes, options);
    options.release();
    bytes = Uint8List(0); // نسخه دارت فایل مدل دیگر لازم نیست
    return KetabOcr._(
        session, alphabet, lineHeight, meta['version'] ?? 'unknown');
  }

  /// خواندن یک صفحه کامل (یک ستون متن). [onProgress] تعداد خط‌های انجام‌شده را می‌دهد.
  Future<PageOcrResult> recognizePage(
    Gray page, {
    void Function(int done, int total)? onProgress,
  }) async {
    final sw = Stopwatch()..start();
    final lh = lineHeight; // فقط یک عدد ساده به isolate می‌رود
    final found = await Isolate.run(() {
      final boxes = <List<int>>[];
      final crops = findLineCrops(page, boxes: boxes);
      return (lines: [for (final c in crops) prepareLine(c, lh)], boxes: boxes);
    });
    final lines = found.lines;
    final texts = <String>[];
    final items = <OcrLine>[];
    var confSum = 0.0;
    for (var i = 0; i < lines.length; i++) {
      final r = await _recognizeLine(lines[i]);
      if (r.text.isNotEmpty) {
        texts.add(r.text);
        confSum += r.confidence;
        items.add(OcrLine(r.text, r.confidence,
            i < found.boxes.length ? found.boxes[i] : const [0, 0, 0, 0]));
      }
      onProgress?.call(i + 1, lines.length);
    }
    return PageOcrResult(
      texts.join('\n'),
      texts.isEmpty ? 0.0 : confSum / texts.length,
      lines.length,
      sw.elapsedMilliseconds,
      items: items,
      width: page.w,
      height: page.h,
    );
  }

  Future<Recognition> _recognizeLine(PreparedLine l) async {
    final image = OrtValueTensor.createTensorWithDataList(
        l.data, [1, 1, l.height, l.paddedWidth]);
    final widths = OrtValueTensor.createTensorWithDataList(
        Int64List.fromList([l.width]), [1]);
    final runOptions = OrtRunOptions();
    List<OrtValue?>? outputs;
    try {
      outputs = await _session
          .runAsync(runOptions, {'image': image, 'widths': widths});
      if (outputs == null || outputs.length < 2) {
        throw StateError('Unexpected model outputs');
      }
      final lp = outputs[0]!.value as List; // [1][T][C]
      final length = ((outputs[1]!.value as List)[0] as num).toInt();
      final rows = lp[0] as List;
      final logprobs = <List<double>>[
        for (final r in rows)
          [for (final v in (r as List)) (v as num).toDouble()]
      ];
      return decodeCtc(logprobs, length, alphabet);
    } finally {
      image.release();
      widths.release();
      runOptions.release();
      if (outputs != null) {
        for (final o in outputs) {
          o?.release();
        }
      }
    }
  }

  /// آزاد کردن حافظه مدل (هنگام خروج از تب OCR)
  void dispose() {
    _session.release();
    OrtEnv.instance.release();
  }
}
