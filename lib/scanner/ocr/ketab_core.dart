// آماده‌سازی هر خط برای مدل و رمزگشایی خروجی آن (CTC)
// Model-side maths of ketab-ocr (ported from ocr.py, Apache-2.0): scaling a line
// to the model height, padding, greedy CTC decoding and reading order.
import 'dart:math' as math;
import 'dart:typed_data';

import 'bidi.dart';
import 'image_ops.dart';

const int kMaxWidth = 1600; // longer lines are squeezed to this width
const int kPadRight = 16; // blank columns after each line, as the model saw in training

/// One line, ready for the model: ink = 1, paper = 0, padded to a multiple of 4.
class PreparedLine {
  PreparedLine(this.data, this.height, this.width, this.paddedWidth);
  final Float32List data; // 1 x 1 x height x paddedWidth
  final int height, width, paddedWidth;
}

PreparedLine prepareLine(Gray crop, int lineHeight) {
  final nw = math.max(8, math.min(kMaxWidth, pyRound(crop.w * lineHeight / crop.h)));
  final r = areaResize(crop, nw, lineHeight);
  final padded = ((nw + kPadRight + 3) ~/ 4) * 4;
  final data = Float32List(lineHeight * padded);
  for (var y = 0; y < lineHeight; y++) {
    for (var x = 0; x < nw; x++) {
      data[y * padded + x] = 1.0 - r.px[y * nw + x] / 255.0;
    }
  }
  return PreparedLine(data, lineHeight, nw, padded);
}

class Recognition {
  Recognition(this.text, this.visual, this.confidence);
  final String text, visual;
  final double confidence;
}

/// Greedy CTC decoding of [logprobs] (rows = time steps, class 0 = blank).
Recognition decodeCtc(List<List<double>> logprobs, int length, List<String> alphabet) {
  final chars = <String>[];
  final conf = <double>[];
  var previous = 0;
  final steps = math.min(length, logprobs.length);
  for (var t = 0; t < steps; t++) {
    final row = logprobs[t];
    var k = 0;
    var best = row[0];
    for (var c = 1; c < row.length; c++) {
      if (row[c] > best) {
        best = row[c];
        k = c;
      }
    }
    final p = math.exp(best);
    if (k != 0 && k != previous) {
      chars.add(alphabet[k - 1]);
      conf.add(p);
    } else if (k != 0) {
      conf[conf.length - 1] = math.max(conf.last, p);
    }
    previous = k;
  }
  final visual = chars.join().trim();
  final c = conf.isEmpty ? 0.0 : conf.reduce((a, b) => a + b) / conf.length;
  return Recognition(logicalFromVisual(visual).trim(), visual, c);
}
