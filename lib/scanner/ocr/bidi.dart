// ترتیب خواندن راست‌به‌چپ متن خروجی OCR (الگوریتم bidi، بدون بسته اضافه)
// Port of ketab-ocr's bidi.py (Apache-2.0): turns the model's left-to-right
// (visual) output into logical reading order. Pure Dart, no packages.
import 'bidi_table.dart';

const Map<String, String> _mirror = {
  '(': ')', ')': '(', '[': ']', ']': '[', '{': '}', '}': '{',
  '<': '>', '>': '<', '«': '»', '»': '«', '‹': '›', '›': '‹',
};
const Map<String, String> _brackets = {'(': ')', '[': ']', '{': '}'};

/// Bidi class name of a code point (BMP table, 'ON' outside it).
String bidiClass(int cp) {
  if (cp < 0 || cp > 0xFFFF) return 'ON';
  var lo = 0, hi = bidiRanges.length ~/ 3 - 1;
  while (lo <= hi) {
    final mid = (lo + hi) >> 1;
    final a = bidiRanges[mid * 3], b = bidiRanges[mid * 3 + 1];
    if (cp < a) {
      hi = mid - 1;
    } else if (cp > b) {
      lo = mid + 1;
    } else {
      return bidiClassNames[bidiRanges[mid * 3 + 2]];
    }
  }
  return 'ON';
}

List<String> _chars(String s) => [for (final r in s.runes) String.fromCharCode(r)];
String _m(String c) => _mirror[c] ?? c;

bool _hasRtl(List<String> s) {
  for (final c in s) {
    final b = bidiClass(c.runes.first);
    if (b == 'R' || b == 'AL') return true;
  }
  return false;
}

/// Visual (left-to-right) string -> logical reading order.
String logicalFromVisual(String visualStr) {
  final visual = _chars(visualStr);
  if (!_hasRtl(visual)) return visualStr;
  final candidates = [
    _islands(visual, true),
    _reverseRuns(visual),
    _islands(visual, false),
  ];
  for (final base in [1, 0]) {
    for (final cand in candidates) {
      if (visualLabel(cand, base) == visualStr) return cand;
    }
  }
  return candidates[0];
}

/// Logical text -> the left-to-right order it is displayed in.
String visualLabel(String text, [int base = 1]) {
  final t = _chars(text);
  final levels = bidiLevels(t, base);
  final order = visualOrder(levels);
  final sb = StringBuffer();
  for (final i in order) {
    sb.write(levels[i] % 2 == 1 ? _m(t[i]) : t[i]);
  }
  return sb.toString();
}

String? _strong(String x) =>
    (x == 'R' || x == 'EN' || x == 'AN') ? 'R' : (x == 'L' ? 'L' : null);
String _asStrong(String x) => (x == 'R' || x == 'EN' || x == 'AN') ? 'R' : x;

List<List<int>> _runs(List<dynamic> items, bool Function(dynamic) test) {
  final runs = <List<int>>[];
  int? start;
  for (var k = 0; k < items.length; k++) {
    if (test(items[k])) {
      start ??= k;
    } else if (start != null) {
      runs.add([start, k]);
      start = null;
    }
  }
  if (start != null) runs.add([start, items.length]);
  return runs;
}

List<List<int>> _bracketPairs(List<String> chars, List<String> types) {
  final stack = <List<dynamic>>[]; // [closing char, index]
  final pairs = <List<int>>[];
  for (var k = 0; k < chars.length; k++) {
    if (types[k] != 'ON') continue;
    final ch = chars[k];
    if (_brackets.containsKey(ch)) {
      if (stack.length < 63) stack.add([_brackets[ch], k]);
    } else if (_brackets.containsValue(ch)) {
      for (var d = stack.length - 1; d >= 0; d--) {
        if (stack[d][0] == ch) {
          pairs.add([stack[d][1] as int, k]);
          stack.removeRange(d, stack.length);
          break;
        }
      }
    }
  }
  return pairs;
}

/// Embedding level per character (UAX #9 rules, as in the Python reference).
List<int> bidiLevels(List<String> text, [int base = 1]) {
  final n = text.length;
  final types = [for (final c in text) bidiClass(c.runes.first)];
  final real = [for (var i = 0; i < n; i++) if (types[i] != 'BN') i];
  var t = [for (final i in real) types[i]];
  final sos = base % 2 == 1 ? 'R' : 'L';
  final embedding = sos;

  for (var k = 0; k < t.length; k++) { // W1
    if (t[k] == 'NSM') t[k] = k > 0 ? t[k - 1] : sos;
  }
  var last = sos;
  for (var k = 0; k < t.length; k++) { // W2
    final x = t[k];
    if (x == 'R' || x == 'L' || x == 'AL') {
      last = x;
    } else if (x == 'EN' && last == 'AL') {
      t[k] = 'AN';
    }
  }
  t = [for (final x in t) x == 'AL' ? 'R' : x]; // W3
  for (var k = 1; k < t.length - 1; k++) { // W4
    if (t[k] == 'ES' && t[k - 1] == 'EN' && t[k + 1] == 'EN') {
      t[k] = 'EN';
    } else if (t[k] == 'CS' &&
        t[k - 1] == t[k + 1] &&
        (t[k - 1] == 'EN' || t[k - 1] == 'AN')) {
      t[k] = t[k - 1];
    }
  }
  for (final r in _runs(t, (x) => x == 'ET')) { // W5
    final s = r[0], e = r[1];
    if ((s > 0 && t[s - 1] == 'EN') || (e < t.length && t[e] == 'EN')) {
      for (var i = s; i < e; i++) {
        t[i] = 'EN';
      }
    }
  }
  t = [for (final x in t) (x == 'ES' || x == 'ET' || x == 'CS') ? 'ON' : x]; // W6
  last = sos;
  for (var k = 0; k < t.length; k++) { // W7
    final x = t[k];
    if (x == 'R' || x == 'L') {
      last = x;
    } else if (x == 'EN' && last == 'L') {
      t[k] = 'L';
    }
  }

  // N0: a bracket pair takes the direction of the text inside it
  final chars = [for (final i in real) text[i]];
  final pairs = _bracketPairs(chars, t)
    ..sort((a, b) => a[0] != b[0] ? a[0].compareTo(b[0]) : a[1].compareTo(b[1]));
  for (final p in pairs) {
    final open = p[0], close = p[1];
    final inside = <String>{};
    for (var i = open + 1; i < close; i++) {
      final s = _strong(t[i]);
      if (s != null) inside.add(s);
    }
    if (inside.isEmpty) continue;
    String direction;
    if (inside.contains(embedding)) {
      direction = embedding;
    } else {
      direction = sos;
      for (var q = open - 1; q >= 0; q--) {
        final s = _strong(t[q]);
        if (s != null) {
          direction = s;
          break;
        }
      }
    }
    t[open] = direction;
    t[close] = direction;
  }

  bool neutral(dynamic x) => x == 'B' || x == 'S' || x == 'WS' || x == 'ON'; // N1, N2
  for (final r in _runs(t, neutral)) {
    final s = r[0], e = r[1];
    final before = s > 0 ? _asStrong(t[s - 1]) : sos;
    final after = e < t.length ? _asStrong(t[e]) : sos;
    final fill = before == after ? before : embedding;
    for (var i = s; i < e; i++) {
      t[i] = fill;
    }
  }

  final resolved = <int>[]; // I1, I2
  for (final x in t) {
    if (base % 2 == 0) {
      resolved.add(base + (x == 'R' ? 1 : (x == 'AN' || x == 'EN') ? 2 : 0));
    } else {
      resolved.add(base + ((x == 'L' || x == 'EN' || x == 'AN') ? 1 : 0));
    }
  }
  final levels = List<int>.filled(n, base);
  for (var j = 0; j < real.length; j++) {
    levels[real[j]] = resolved[j];
  }
  for (var i = 0; i < n; i++) {
    if (types[i] == 'BN') {
      levels[i] = i > 0 ? levels[i - 1] : (i + 1 < n ? levels[i + 1] : base);
    }
  }
  var i = n - 1; // L1
  while (i >= 0 && (types[i] == 'WS' || types[i] == 'BN')) {
    levels[i] = base;
    i--;
  }
  return levels;
}

/// L2: character indices in left-to-right display order.
List<int> visualOrder(List<int> levels) {
  final order = List<int>.generate(levels.length, (i) => i);
  final odd = [for (final l in levels) if (l % 2 == 1) l];
  if (odd.isEmpty) return order;
  var maxL = levels.reduce((a, b) => a > b ? a : b);
  var minOdd = odd.reduce((a, b) => a < b ? a : b);
  for (var level = maxL; level >= minOdd; level--) {
    for (final r in _runs(order, (i) => levels[i as int] >= level)) {
      final s = r[0], e = r[1];
      final seg = order.sublist(s, e).reversed.toList();
      order.setRange(s, e, seg);
    }
  }
  return order;
}

String _reverseRuns(List<String> visual) {
  final rev = [for (final c in visual.reversed) _m(c)];
  final levels = bidiLevels(rev, 1);
  final out = <String>[];
  var i = 0;
  while (i < rev.length) {
    if (levels[i] % 2 == 0) {
      var j = i;
      while (j < rev.length && levels[j] % 2 == 0) {
        j++;
      }
      out.addAll([for (final c in rev.sublist(i, j).reversed) _m(c)]);
      i = j;
    } else {
      out.add(rev[i]);
      i++;
    }
  }
  return out.join();
}

int _openBrackets(List<String> s) {
  var total = 0;
  for (final p in const ['()', '[]', '{}']) {
    for (final c in s) {
      if (c == p[0]) total++;
      if (c == p[1]) total--;
    }
  }
  return total;
}

String _islands(List<String> visual, bool digitsJoin) {
  String kind(String c) {
    final b = bidiClass(c.runes.first);
    if (b == 'L' || (digitsJoin && (b == 'EN' || b == 'AN'))) return 'ltr';
    if (b == 'R' || b == 'AL') return 'rtl';
    return (b == 'EN' || b == 'AN') ? 'digit' : 'neutral';
  }

  final kinds = [for (final c in visual) kind(c)];
  final tokens = <String>[];
  var i = 0;
  while (i < visual.length) {
    if (kinds[i] == 'ltr' || kinds[i] == 'digit') {
      final k = kinds[i];
      var j = i, last = i;
      while (j < visual.length &&
          kinds[j] != 'rtl' &&
          !((kinds[j] == 'ltr' || kinds[j] == 'digit') && kinds[j] != k)) {
        if (kinds[j] == k) last = j;
        j++;
      }
      while (last + 1 < visual.length &&
          (visual[last + 1] == ')' || visual[last + 1] == ']' || visual[last + 1] == '}') &&
          _openBrackets(visual.sublist(i, last + 1)) > 0) {
        last++;
      }
      tokens.add(visual.sublist(i, last + 1).join());
      i = last + 1;
    } else {
      tokens.add(_m(visual[i]));
      i++;
    }
  }
  return tokens.reversed.join();
}
