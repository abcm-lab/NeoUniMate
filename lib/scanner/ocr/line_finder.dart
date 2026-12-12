// پیدا کردن خط‌های متن در صفحه (در isolate جدا اجرا می‌شود)
// Finds the text lines of a page and cuts them out the way ketab-ocr's own
// `line_crops` does (ported from its ocr.py, Apache-2.0). Differences, all in the
// lighting correction only: paper brightness is estimated on a shrunken copy of
// the page, and the decisions (inverted page? uneven light? faint print?) are made
// once for the page instead of for every crop.
import 'dart:math' as math;
import 'dart:typed_data';

import 'image_ops.dart';

const double kGap = 0.15; // row gaps up to this many line heights are inside a line
const double kGrow = 0.3; // how far stroke edges may widen the box (line heights)
const double kInkLevel = 0.5;
const double kUneven = 40; // paper brightness range that counts as uneven lighting
const double kFaint = 100; // ink-to-paper range below which print counts as faint
const int kAnalysisSide = 1600; // longest side of the copy used to find lines

/// Row ranges [top, bottom) that hold a line of text (port of text_bands).
List<List<int>> textBands(Uint8List ink, int w, int h) {
  final thr = math.max(1.0, 0.003 * w);
  final rows = List<bool>.filled(h, false);
  for (var y = 0; y < h; y++) {
    var s = 0;
    final o = y * w;
    for (var x = 0; x < w; x++) {
      s += ink[o + x];
    }
    rows[y] = s > thr;
  }
  var runs = <List<int>>[];
  int? start;
  for (var y = 0; y <= h; y++) {
    final on = y < h && rows[y];
    if (on && start == null) start = y;
    if (!on && start != null) {
      runs.add([start, y]);
      start = null;
    }
  }
  if (runs.isEmpty) return [];
  int tallestOf(List<List<int>> r) => r.map((e) => e[1] - e[0]).reduce(math.max);
  var tallest = tallestOf(runs);
  final joined = <List<int>>[List<int>.of(runs[0])];
  for (var i = 1; i < runs.length; i++) {
    final a = runs[i][0], b = runs[i][1];
    if (a - joined.last[1] <= math.max(1.0, kGap * tallest)) {
      joined.last[1] = b;
    } else {
      joined.add([a, b]);
    }
  }
  runs = joined;
  tallest = tallestOf(runs);
  final bands = [
    for (final r in runs) if (r[1] - r[0] >= 0.4 * tallest) List<int>.of(r)
  ];
  final thin = [
    for (final r in runs) if (r[1] - r[0] < 0.4 * tallest) r
  ];
  final order = List<int>.generate(thin.length, (i) => i)
    ..sort((i, j) {
      final c = (thin[i][0] - thin[i][1]).compareTo(thin[j][0] - thin[j][1]);
      return c != 0 ? c : i.compareTo(j); // stable
    });
  final lines = <List<int>>[];
  for (final idx in order) {
    final a = thin[idx][0], b = thin[idx][1];
    List<int> near = bands[0];
    var best = math.max(a - near[1], near[0] - b);
    for (final r in bands) {
      final d = math.max(a - r[1], r[0] - b);
      if (d < best) {
        best = d;
        near = r;
      }
    }
    if (best <= 0.5 * (near[1] - near[0])) {
      near[0] = math.min(near[0], a);
      near[1] = math.max(near[1], b);
    } else if (b - a >= 0.25 * tallest) {
      lines.add([a, b]);
    }
  }
  bands.addAll(lines);
  bands.sort((p, q) => p[0] != q[0] ? p[0].compareTo(q[0]) : p[1].compareTo(q[1]));
  final full = [
    for (final r in bands)
      if (!((r[0] == 0 || r[1] == h) && r[1] - r[0] < 0.75 * tallest)) r
  ];
  return full.isNotEmpty ? full : bands;
}

/// The parts of [mask] connected (8-neighbours) to a seed pixel (port of _joined).
Uint8List joinedMask(Uint8List mask, Uint8List seeds, int w, int h) {
  final n = w * h;
  final parent = Int32List(n);
  for (var i = 0; i < n; i++) {
    parent[i] = i;
  }
  int find(int x) {
    while (parent[x] != x) {
      parent[x] = parent[parent[x]];
      x = parent[x];
    }
    return x;
  }

  void union(int a, int b) {
    final ra = find(a), rb = find(b);
    if (ra == rb) return;
    if (ra < rb) {
      parent[rb] = ra;
    } else {
      parent[ra] = rb;
    }
  }

  var any = false;
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final i = y * w + x;
      if (mask[i] == 0) continue;
      any = true;
      if (x > 0 && mask[i - 1] != 0) union(i, i - 1);
      if (y > 0) {
        if (mask[i - w] != 0) union(i, i - w);
        if (x > 0 && mask[i - w - 1] != 0) union(i, i - w - 1);
        if (x < w - 1 && mask[i - w + 1] != 0) union(i, i - w + 1);
      }
    }
  }
  if (!any) return seeds;
  final keep = Uint8List(n);
  for (var i = 0; i < n; i++) {
    if (mask[i] != 0 && seeds[i] != 0) keep[find(i)] = 1;
  }
  final out = Uint8List(n);
  var outSum = 0, seedSum = 0;
  for (var i = 0; i < n; i++) {
    if (seeds[i] != 0) seedSum++;
    final v = seeds[i] != 0 || (mask[i] != 0 && keep[find(i)] != 0);
    if (v) {
      out[i] = 1;
      outSum++;
    }
  }
  if (outSum / n > 0.3 && outSum > 3 * math.max(1, seedSum)) return seeds;
  return out;
}

bool _isDark(Uint8List px) {
  final p = percentiles(px, [1, 99]);
  final lo = p[0], hi = p[1];
  if (hi - lo < 25) return false;
  final mid = (lo + hi) / 2;
  var c = 0;
  for (final v in px) {
    if (v > mid) c++;
  }
  return c / px.length < 0.5;
}

/// Smooth estimate of the blank paper (computed on a small copy of the page).
class PaperMap {
  PaperMap(this.small, this.pageW, this.pageH);
  final Gray small;
  final int pageW, pageH;

  double sample(int x, int y) {
    final u = ((x + 0.5) * small.w / pageW - 0.5).clamp(0.0, small.w - 1.0);
    final v = ((y + 0.5) * small.h / pageH - 0.5).clamp(0.0, small.h - 1.0);
    final x0 = u.floor(), y0 = v.floor();
    final x1 = math.min(x0 + 1, small.w - 1), y1 = math.min(y0 + 1, small.h - 1);
    final fx = u - x0, fy = v - y0;
    double p(int xx, int yy) => small.px[yy * small.w + xx].toDouble();
    return (p(x0, y0) * (1 - fx) + p(x1, y0) * fx) * (1 - fy) +
        (p(x0, y1) * (1 - fx) + p(x1, y1) * fx) * fy;
  }
}

PaperMap buildPaper(Gray g) {
  final d = math.max(1, math.min(g.w, g.h) ~/ 96);
  final small = d == 1
      ? g
      : areaResize(g, math.max(1, (g.w / d).round()), math.max(1, (g.h / d).round()));
  final k = math.max(3, (math.min(small.w, small.h) ~/ 3) | 1);
  final paper = boxBlur(closeEllipse(small, k), k);
  return PaperMap(paper, g.w, g.h);
}

/// What the page needs before its lines are cut out (the model's own view).
class PageNorm {
  PageNorm(this.dark, this.paper, this.stretchLo, this.stretchHi);
  final bool dark;
  final PaperMap? paper; // set when the lighting is uneven
  final double? stretchLo, stretchHi; // set when the print is faint

  int apply(int v, int x, int y) {
    var o = v.toDouble();
    if (dark) o = 255 - o;
    if (paper != null) {
      o = o / math.max(paper!.sample(x, y), 1.0) * 255;
      o = o.clamp(0.0, 255.0).truncateToDouble();
    }
    if (stretchLo != null) {
      o = ((o - stretchLo!) * (255.0 / (stretchHi! - stretchLo!))).clamp(0.0, 255.0).truncateToDouble();
    }
    return o.toInt();
  }
}

Gray _stretch(Gray g) {
  final p = percentiles(g.px, [1, 99]);
  if (p[1] - p[0] < 25) return g;
  final out = Gray(g.w, g.h);
  final f = 255.0 / (p[1] - p[0]);
  for (var i = 0; i < g.px.length; i++) {
    out.px[i] = ((g.px[i] - p[0]) * f).clamp(0.0, 255.0).truncate();
  }
  return out;
}

Gray _flatten(Gray g, PaperMap paper) {
  final out = Gray(g.w, g.h);
  for (var y = 0; y < g.h; y++) {
    for (var x = 0; x < g.w; x++) {
      final v = g.px[y * g.w + x] / math.max(paper.sample(x, y), 1.0) * 255;
      out.px[y * g.w + x] = v.clamp(0.0, 255.0).truncate();
    }
  }
  return out;
}

class LineCrops {
  LineCrops(this.crops, this.norm);
  final List<Gray> crops; // normalised, ready to scale to the model's line height
  final PageNorm? norm;
}

/// Cuts the text lines out of a page (grayscale, dark text on light paper or
/// the reverse). Returns an empty list for a blank page.
/// اگر [boxes] داده شود، جعبه هر خط (x0, y0, x1, y1 در مختصات صفحه) هم در آن ریخته می‌شود.
List<Gray> findLineCrops(Gray page, {List<List<int>>? boxes}) {
  if (math.min(page.w, page.h) < 4) return [];
  // analysis copy
  final long = math.max(page.w, page.h);
  Gray a = page;
  if (long > kAnalysisSide) {
    final s = kAnalysisSide / long;
    a = areaResize(page, math.max(4, (page.w * s).round()), math.max(4, (page.h * s).round()));
  }
  final dark = _isDark(a.px);
  var work = a;
  if (dark) {
    work = Gray(a.w, a.h, Uint8List.fromList([for (final v in a.px) 255 - v]));
  }
  PaperMap? paper;
  var uneven = false;
  var gFlat = work;
  var gentle = work;
  if (math.min(work.w, work.h) >= 8) {
    paper = buildPaper(work);
    final pp = percentiles(paper.small.px, [5, 95]);
    uneven = pp[1] - pp[0] > kUneven;
    gFlat = _flatten(work, paper);
    gentle = uneven ? gFlat : work;
  }
  final g = _stretch(gFlat);
  final gp = percentiles(gentle.px, [1, 99]);
  final faint = gp[1] - gp[0] < kFaint && gp[1] - gp[0] >= 25;
  final norm = PageNorm(
      dark,
      (uneven && paper != null) ? PaperMap(paper.small, page.w, page.h) : null,
      faint ? gp[0] : null,
      faint ? gp[1] : null);

  var gmin = 255, gmax = 0;
  for (final v in g.px) {
    if (v < gmin) gmin = v;
    if (v > gmax) gmax = v;
  }
  if (gmax - gmin < 25) return [];

  final blurred = medianBlur3(g);
  final thr = otsu(blurred.px);
  var lo = 255;
  for (final v in blurred.px) {
    if (v < lo) lo = v;
  }
  final hi = percentiles(blurred.px, [99])[0];
  final strict = math.min(thr.toDouble(), lo + kInkLevel * (hi - lo));
  final loose = math.min(thr.toDouble(), lo + 0.8 * (hi - lo));
  final n = g.w * g.h;
  final inkCore = Uint8List(n), gStrict = Uint8List(n), gLoose = Uint8List(n);
  for (var i = 0; i < n; i++) {
    if (blurred.px[i] <= strict) inkCore[i] = 1;
    if (g.px[i] <= strict) gStrict[i] = 1;
    if (g.px[i] <= loose) gLoose[i] = 1;
  }
  final ink = joinedMask(gStrict, inkCore, g.w, g.h);
  final soft = joinedMask(gLoose, ink, g.w, g.h);
  final bands = textBands(ink, g.w, g.h);
  if (bands.isEmpty) return [];

  final height = g.h, width = g.w;
  final fx = page.w / g.w, fy = page.h / g.h;
  final crops = <Gray>[];
  for (var i = 0; i < bands.length; i++) {
    final top = bands[i][0], bottom = bands[i][1];
    var first = -1, last = -1;
    for (var x = 0; x < width && first < 0; x++) {
      for (var y = top; y < bottom; y++) {
        if (ink[y * width + x] != 0) {
          first = x;
          break;
        }
      }
    }
    if (first < 0) continue;
    for (var x = width - 1; x >= 0 && last < 0; x--) {
      for (var y = top; y < bottom; y++) {
        if (ink[y * width + x] != 0) {
          last = x;
          break;
        }
      }
    }
    var th = bottom - top;
    final up = i > 0 ? (bands[i - 1][1] + top) ~/ 2 : 0;
    final down = i + 1 < bands.length ? (bottom + bands[i + 1][0]) ~/ 2 : height;
    final grow = math.max(1, pyRound(kGrow * th));
    var left = first, right = last + 1;
    final need = math.max(1.0, 0.003 * (right - left));
    var t = top, b = bottom;
    int rowSum(int y, int x0, int x1) {
      var s = 0;
      for (var x = x0; x < x1; x++) {
        s += soft[y * width + x];
      }
      return s;
    }

    bool colAny(int x, int y0, int y1) {
      for (var y = y0; y < y1; y++) {
        if (soft[y * width + x] != 0) return true;
      }
      return false;
    }

    while (t > math.max(up, top - grow) && rowSum(t - 1, left, right) >= need) {
      t--;
    }
    while (b < math.min(down, bottom + grow) && rowSum(b, left, right) >= need) {
      b++;
    }
    while (left > math.max(0, first - grow) && colAny(left - 1, t, b)) {
      left--;
    }
    while (right < math.min(width, last + 1 + grow) && colAny(right, t, b)) {
      right++;
    }
    th = b - t;
    final pv = math.max(2, pyRound(0.2 * th)), ph = math.max(2, pyRound(0.4 * th));
    final r0 = math.max(up, t - pv), r1 = math.min(down, b + pv);
    final c0 = math.max(0, left - ph), c1 = math.min(width, right + ph);
    // back to page coordinates
    final pr0 = (r0 * fy).floor().clamp(0, page.h), pr1 = (r1 * fy).ceil().clamp(0, page.h);
    final pc0 = (c0 * fx).floor().clamp(0, page.w), pc1 = (c1 * fx).ceil().clamp(0, page.w);
    if (pr1 <= pr0 || pc1 <= pc0) continue;
    final crop = Gray(pc1 - pc0, pr1 - pr0);
    for (var y = pr0; y < pr1; y++) {
      for (var x = pc0; x < pc1; x++) {
        crop.px[(y - pr0) * crop.w + (x - pc0)] = norm.apply(page.px[y * page.w + x], x, y);
      }
    }
    crops.add(crop);
    boxes?.add([pc0, pr0, pc1, pr1]);
  }
  return crops;
}
