// عملیات ساده تصویر (تغییر اندازه، آستانه، چرخش) با Dart خالص
// Small image helpers (no packages). They follow OpenCV/numpy behaviour where
// ketab-ocr's preprocessing depends on it (checked against them in tool/verify_*).
import 'dart:math' as math;
import 'dart:typed_data';

class Gray {
  Gray(this.w, this.h, [Uint8List? px]) : px = px ?? Uint8List(w * h);
  final int w, h;
  final Uint8List px;
  Gray copy() => Gray(w, h, Uint8List.fromList(px));
}

/// Python's round(): halves go to the even number.
int pyRound(double x) {
  final f = x.floorToDouble();
  final d = x - f;
  final fi = f.toInt();
  if (d < 0.5) return fi;
  if (d > 0.5) return fi + 1;
  return fi.isEven ? fi : fi + 1;
}

/// numpy.percentile (linear) for uint8 data, several q at once.
List<double> percentiles(Uint8List a, List<double> qs) {
  final hist = List<int>.filled(256, 0);
  for (final v in a) {
    hist[v]++;
  }
  final n = a.length;
  int kth(int k) {
    var c = 0;
    for (var v = 0; v < 256; v++) {
      c += hist[v];
      if (k < c) return v;
    }
    return 255;
  }

  return [
    for (final q in qs)
      () {
        final pos = (n - 1) * (q / 100.0);
        final lo = pos.floor(), hi = pos.ceil();
        final t = pos - lo;
        final x = kth(lo).toDouble(), y = kth(hi).toDouble();
        final diff = y - x;
        return t >= 0.5 ? y - diff * (1 - t) : x + diff * t;
      }()
  ];
}

/// cv2.threshold(..., THRESH_OTSU) threshold value.
int otsu(Uint8List a) {
  final h = List<int>.filled(256, 0);
  for (final v in a) {
    h[v]++;
  }
  final scale = 1.0 / a.length;
  var mu = 0.0;
  for (var i = 0; i < 256; i++) {
    mu += i * h[i].toDouble();
  }
  mu *= scale;
  var q1 = 0.0, mu1 = 0.0, maxSigma = 0.0;
  var maxVal = 0;
  const eps = 1.1920928955078125e-07;
  for (var i = 0; i < 256; i++) {
    final pi = h[i] * scale;
    mu1 *= q1;
    q1 += pi;
    final q2 = 1.0 - q1;
    if (math.min(q1, q2) < eps || math.max(q1, q2) > 1.0 - eps) continue;
    mu1 = (mu1 + i * pi) / q1;
    final mu2 = (mu - q1 * mu1) / q2;
    final sigma = q1 * q2 * (mu1 - mu2) * (mu1 - mu2);
    if (sigma > maxSigma) {
      maxSigma = sigma;
      maxVal = i;
    }
  }
  return maxVal;
}

/// cv2.medianBlur(img, 3) (border replicated).
Gray medianBlur3(Gray s) {
  final w = s.w, h = s.h, src = s.px;
  final out = Gray(w, h);
  final v = List<int>.filled(9, 0);
  for (var y = 0; y < h; y++) {
    final y0 = y > 0 ? y - 1 : 0, y1 = y < h - 1 ? y + 1 : h - 1;
    for (var x = 0; x < w; x++) {
      final x0 = x > 0 ? x - 1 : 0, x1 = x < w - 1 ? x + 1 : w - 1;
      v[0] = src[y0 * w + x0]; v[1] = src[y0 * w + x]; v[2] = src[y0 * w + x1];
      v[3] = src[y * w + x0]; v[4] = src[y * w + x]; v[5] = src[y * w + x1];
      v[6] = src[y1 * w + x0]; v[7] = src[y1 * w + x]; v[8] = src[y1 * w + x1];
      // partial selection sort up to the 5th smallest
      for (var i = 0; i < 5; i++) {
        var m = i;
        for (var j = i + 1; j < 9; j++) {
          if (v[j] < v[m]) m = j;
        }
        final t = v[i]; v[i] = v[m]; v[m] = t;
      }
      out.px[y * w + x] = v[4];
    }
  }
  return out;
}

class _Tab {
  _Tab(this.di, this.si, this.alpha);
  final List<int> di, si;
  final List<double> alpha;
}

/// OpenCV's INTER_AREA weight table for one axis.
_Tab _areaTab(int ssize, int dsize) {
  final scale = ssize / dsize;
  final di = <int>[], si = <int>[];
  final al = <double>[];
  for (var dx = 0; dx < dsize; dx++) {
    final fsx1 = dx * scale, fsx2 = fsx1 + scale;
    final cell = math.min(scale, ssize - fsx1);
    var sx1 = fsx1.ceil(), sx2 = fsx2.floor();
    sx2 = math.min(sx2, ssize - 1);
    sx1 = math.min(sx1, sx2);
    if (sx1 - fsx1 > 1e-3) {
      di.add(dx); si.add(sx1 - 1); al.add((sx1 - fsx1) / cell);
    }
    for (var sx = sx1; sx < sx2; sx++) {
      di.add(dx); si.add(sx); al.add(1.0 / cell);
    }
    if (fsx2 - sx2 > 1e-3) {
      di.add(dx); si.add(sx2);
      al.add(math.min(math.min(fsx2 - sx2, 1.0), cell) / cell);
    }
  }
  return _Tab(di, si, al);
}

/// cv2.resize(..., INTER_AREA) for 8-bit gray.
Gray areaResize(Gray s, int nw, int nh) {
  if (nw == s.w && nh == s.h) return s.copy();
  final xt = _areaTab(s.w, nw), yt = _areaTab(s.h, nh);
  // horizontal pass: s.h rows x nw cols (float)
  final tmp = Float32List(s.h * nw);
  for (var y = 0; y < s.h; y++) {
    final row = y * s.w, o = y * nw;
    for (var k = 0; k < xt.di.length; k++) {
      tmp[o + xt.di[k]] += (s.px[row + xt.si[k]] * xt.alpha[k]);
    }
  }
  final out = Gray(nw, nh);
  final acc = Float64List(nw);
  var k = 0;
  for (var dy = 0; dy < nh; dy++) {
    for (var i = 0; i < nw; i++) {
      acc[i] = 0;
    }
    while (k < yt.di.length && yt.di[k] == dy) {
      final o = yt.si[k] * nw, a = yt.alpha[k];
      for (var i = 0; i < nw; i++) {
        acc[i] += tmp[o + i] * a;
      }
      k++;
    }
    for (var i = 0; i < nw; i++) {
      final v = (acc[i] + 0.5).floor();
      out.px[dy * nw + i] = v < 0 ? 0 : (v > 255 ? 255 : v);
    }
  }
  return out;
}

/// Morphological closing with an elliptical k x k element (OpenCV's shape);
/// pixels outside the image are ignored.
Gray closeEllipse(Gray s, int k) {
  final r = k ~/ 2, c = k ~/ 2;
  final dxs = List<int>.filled(k, -1);
  for (var i = 0; i < k; i++) {
    final dy = i - r;
    if (dy.abs() <= r) {
      final inv = r > 0 ? 1.0 / (r * r) : 0.0;
      dxs[i] = math.sqrt((r * r - dy * dy) * inv * c * c).round();
    }
  }
  Gray pass(Gray src, bool dilate) {
    final out = Gray(src.w, src.h);
    for (var y = 0; y < src.h; y++) {
      for (var x = 0; x < src.w; x++) {
        var best = dilate ? 0 : 255;
        for (var i = 0; i < k; i++) {
          final dx = dxs[i];
          if (dx < 0) continue;
          final yy = y + i - r;
          if (yy < 0 || yy >= src.h) continue;
          final xa = math.max(x - dx, 0), xb = math.min(x + dx, src.w - 1);
          final row = yy * src.w;
          for (var xx = xa; xx <= xb; xx++) {
            final v = src.px[row + xx];
            if (dilate ? v > best : v < best) best = v;
          }
        }
        out.px[y * src.w + x] = best;
      }
    }
    return out;
  }

  return pass(pass(s, true), false);
}

int _reflect101(int i, int n) {
  if (n == 1) return 0;
  while (i < 0 || i >= n) {
    if (i < 0) i = -i;
    if (i >= n) i = 2 * (n - 1) - i;
  }
  return i;
}

/// cv2.blur(img, (k, k)) with the default reflect-101 border.
Gray boxBlur(Gray s, int k) {
  final r = k ~/ 2;
  final tmp = Float64List(s.w * s.h);
  for (var y = 0; y < s.h; y++) {
    for (var x = 0; x < s.w; x++) {
      var sum = 0;
      for (var d = -r; d <= r; d++) {
        sum += s.px[y * s.w + _reflect101(x + d, s.w)];
      }
      tmp[y * s.w + x] = sum.toDouble();
    }
  }
  final out = Gray(s.w, s.h);
  final area = (2 * r + 1) * (2 * r + 1);
  for (var y = 0; y < s.h; y++) {
    for (var x = 0; x < s.w; x++) {
      var sum = 0.0;
      for (var d = -r; d <= r; d++) {
        sum += tmp[_reflect101(y + d, s.h) * s.w + x];
      }
      out.px[y * s.w + x] = (sum / area).round().clamp(0, 255);
    }
  }
  return out;
}

/// Rotates clockwise by [turns] quarter turns (0..3).
Gray rotateQuarter(Gray g, int turns) {
  final t = ((turns % 4) + 4) % 4;
  if (t == 0) return g;
  final w = g.w, h = g.h;
  final out = t == 2 ? Gray(w, h) : Gray(h, w);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final v = g.px[y * w + x];
      switch (t) {
        case 1: // 90 degrees clockwise
          out.px[x * h + (h - 1 - y)] = v;
        case 2:
          out.px[(h - 1 - y) * w + (w - 1 - x)] = v;
        default: // 270 degrees clockwise
          out.px[(w - 1 - x) * h + y] = v;
      }
    }
  }
  return out;
}
