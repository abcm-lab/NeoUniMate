// باز کردن عکس و تبدیل آن به خاکستری با رمزگشای خود Flutter
// Decodes a JPEG/PNG file to an 8-bit gray page using Flutter's own decoder.
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'image_ops.dart';

/// [maxSide] limits the longest side (bigger photos are shrunk while decoding,
/// which also keeps memory low).
Future<Gray> decodeGray(Uint8List bytes, {int maxSide = 2400}) async {
  final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
  ui.ImageDescriptor? desc;
  ui.Codec? codec;
  ui.Image? image;
  try {
    desc = await ui.ImageDescriptor.encoded(buffer);
    final longSide = math.max(desc.width, desc.height);
    int? tw, th;
    if (longSide > maxSide) {
      final s = maxSide / longSide;
      tw = math.max(1, (desc.width * s).round());
      th = math.max(1, (desc.height * s).round());
    }
    codec = await desc.instantiateCodec(targetWidth: tw, targetHeight: th);
    final frame = await codec.getNextFrame();
    image = frame.image;
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    if (data == null) throw StateError('Could not read the image pixels');
    final rgba = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    final g = Gray(image.width, image.height);
    for (var i = 0, p = 0; i < g.px.length; i++, p += 4) {
      // same weights as PIL's convert("L")
      g.px[i] = (rgba[p] * 19595 + rgba[p + 1] * 38470 + rgba[p + 2] * 7471 + 0x8000) >> 16;
    }
    return g;
  } finally {
    image?.dispose();
    codec?.dispose();
    desc?.dispose();
    buffer.dispose();
  }
}
