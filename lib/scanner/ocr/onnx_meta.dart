// خواندن الفبا و ارتفاع خط از داخل خود فایل مدل ONNX
// Reads the custom metadata (alphabet, line_height, version...) from an ONNX
// file without loading any ONNX library: walks the top-level protobuf fields
// of ModelProto and decodes field 14 (metadata_props). The big graph field is
// skipped by its length, so this is instant even for large models.
import 'dart:convert';
import 'dart:typed_data';

Map<String, String> readOnnxMetadata(Uint8List b) {
  final out = <String, String>{};
  var p = 0;

  int varint(int limit) {
    var r = 0, shift = 0;
    while (true) {
      if (p >= limit) throw const FormatException('Truncated ONNX file');
      final x = b[p++];
      r |= (x & 0x7f) << shift;
      if (x < 0x80) return r;
      shift += 7;
      if (shift > 63) throw const FormatException('Bad varint');
    }
  }

  // Walks the fields of a message between [start, end). For entries of
  // metadata_props: field 1 = key, field 2 = value.
  void entry(int start, int end) {
    final saved = p;
    p = start;
    String? key, value;
    while (p < end) {
      final tag = varint(end);
      final field = tag >> 3, wt = tag & 7;
      if (wt == 2) {
        final len = varint(end);
        if (p + len > end) throw const FormatException('Bad entry');
        final s = utf8.decode(b.sublist(p, p + len), allowMalformed: true);
        if (field == 1) key = s;
        if (field == 2) value = s;
        p += len;
      } else if (wt == 0) {
        varint(end);
      } else if (wt == 1) {
        p += 8;
      } else if (wt == 5) {
        p += 4;
      } else {
        throw const FormatException('Bad wire type');
      }
    }
    if (key != null) out[key] = value ?? '';
    p = saved;
  }

  while (p < b.length) {
    final tag = varint(b.length);
    final field = tag >> 3, wt = tag & 7;
    switch (wt) {
      case 0:
        varint(b.length);
      case 1:
        p += 8;
      case 2:
        final len = varint(b.length);
        if (p + len > b.length) throw const FormatException('Truncated ONNX file');
        if (field == 14) entry(p, p + len);
        p += len;
      case 5:
        p += 4;
      default:
        throw const FormatException('Not an ONNX file');
    }
  }
  return out;
}
