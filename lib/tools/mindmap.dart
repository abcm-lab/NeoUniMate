import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../db/app_db.dart';
import '../models/models.dart';
import '../utils/fa.dart';
import '../widgets/anim.dart';
import '../widgets/glass.dart';

/// یک گره نقشه ذهنی
class _MNode {
  String text;
  int color; // اندیس palette
  bool collapsed;
  final List<_MNode> kids;
  _MNode(this.text,
      {this.color = 0, this.collapsed = false, List<_MNode>? kids})
      : kids = kids ?? [];

  Map<String, Object?> toJson() => {
        't': text,
        'c': color,
        if (collapsed) 'x': true,
        'k': kids.map((k) => k.toJson()).toList(),
      };

  factory _MNode.fromJson(Map<String, dynamic> m) => _MNode(
        m['t'] as String? ?? '',
        color: m['c'] as int? ?? 0,
        collapsed: m['x'] == true,
        kids: [
          for (final k in (m['k'] as List? ?? []))
            _MNode.fromJson(Map<String, dynamic>.from(k as Map))
        ],
      );
}

/// ردیف جدول mindmaps
class _MapRow {
  final int id;
  final String title;
  final int? courseId;
  final DateTime updated;
  final int nodes;
  _MapRow(this.id, this.title, this.courseId, this.updated, this.nodes);
}

int _countNodes(Map<String, dynamic> m) =>
    1 +
    (m['k'] as List? ?? []).fold<int>(
        0, (s, k) => s + _countNodes(Map<String, dynamic>.from(k as Map)));

// ---------- پایگاه داده (SQL خام) ----------
Future<List<_MapRow>> _maps() async {
  final db = await AppDb.instance.db;
  final rows =
      await db.rawQuery('SELECT * FROM mindmaps ORDER BY updated DESC');
  return rows.map((r) {
    var n = 1;
    try {
      n = _countNodes(jsonDecode(r['data'] as String) as Map<String, dynamic>);
    } catch (_) {}
    return _MapRow(r['id'] as int, r['title'] as String, r['course_id'] as int?,
        DateTime.tryParse(r['updated'] as String) ?? DateTime.now(), n);
  }).toList();
}

Future<int> _createMap(String title, int? courseId) async {
  final db = await AppDb.instance.db;
  return db.insert('mindmaps', {
    'title': title,
    'course_id': courseId,
    'data': jsonEncode(_MNode(title).toJson()),
    'updated': DateTime.now().toIso8601String(),
  });
}

Future<void> _updateMap(int id, Map<String, Object?> v) async {
  final db = await AppDb.instance.db;
  await db.update(
      'mindmaps', {...v, 'updated': DateTime.now().toIso8601String()},
      where: 'id = ?', whereArgs: [id]);
}

Future<List<Course>> _termCourses() async {
  final t = await AppDb.instance.activeTerm();
  if (t == null) return <Course>[];
  return AppDb.instance.courses(t.id!);
}

Future<String?> _askText(BuildContext context, String label,
    [String initial = '']) async {
  final c = TextEditingController(text: initial);
  final r = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(label),
      content: TextField(
          controller: c,
          autofocus: true,
          onSubmitted: (v) => Navigator.pop(ctx, v.trim())),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx), child: const Text('انصراف')),
        FilledButton(
            onPressed: () => Navigator.pop(ctx, c.text.trim()),
            child: const Text('ثبت')),
      ],
    ),
  );
  c.dispose();
  return r;
}

/// فهرست نقشه‌های ذهنی
class MindMapListScreen extends StatefulWidget {
  const MindMapListScreen({super.key});

  @override
  State<MindMapListScreen> createState() => _MindMapListScreenState();
}

class _MindMapListScreenState extends State<MindMapListScreen> {
  List<_MapRow> maps = [];
  Map<int, String> courseNames = {};
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final m = await _maps();
    final c = await AppDb.instance.allCourses();
    if (!mounted) return;
    setState(() {
      maps = m;
      courseNames = {for (final x in c) x.id!: x.name};
      loading = false;
    });
  }

  Future<void> _open(int id) async {
    await Navigator.push(
        context, MaterialPageRoute(builder: (_) => MindMapEditor(mapId: id)));
    _load();
  }

  Future<void> _create() async {
    final t = await _askText(context, 'موضوع نقشه ذهنی');
    if (t == null || t.isEmpty) return;
    final id = await _createMap(t, null);
    if (mounted) _open(id);
  }

  Future<int?> _pickCourse(int? current) async {
    final cs = await _termCourses();
    if (!mounted) return null;
    if (cs.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('ترم جاری درسی ندارد')));
      return null;
    }
    return showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          ListTile(
              leading: const Icon(Icons.link_off),
              title: const Text('بدون درس'),
              onTap: () => Navigator.pop(ctx, -1)),
          for (final c in cs)
            ListTile(
              leading: Icon(Icons.circle, color: Color(c.color), size: 16),
              title: Text(c.name),
              trailing: c.id == current ? const Icon(Icons.check) : null,
              onTap: () => Navigator.pop(ctx, c.id),
            ),
        ]),
      ),
    );
  }

  Future<void> _menu(_MapRow m, String v) async {
    switch (v) {
      case 'rename':
        final t = await _askText(context, 'نام تازه', m.title);
        if (t != null && t.isNotEmpty) await _updateMap(m.id, {'title': t});
      case 'course':
        final c = await _pickCourse(m.courseId);
        if (c != null) {
          await _updateMap(m.id, {'course_id': c == -1 ? null : c});
        }
      case 'delete':
        final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text('«${m.title}» حذف شود؟'),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('انصراف')),
              FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('حذف')),
            ],
          ),
        );
        if (ok == true) {
          final db = await AppDb.instance.db;
          await db.delete('mindmaps', where: 'id = ?', whereArgs: [m.id]);
        }
    }
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('نقشه ذهنی')),
      floatingActionButton: FloatingActionButton.extended(
          onPressed: _create,
          icon: const Icon(Icons.add),
          label: const Text('نقشه تازه')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 90),
        children: [
          const Glass(
            padding: EdgeInsets.all(12),
            child: Row(children: [
              IconBadge(Icons.account_tree_outlined, Color(0xFF8B5CF6),
                  size: 38),
              SizedBox(width: 12),
              Expanded(
                child: Text(
                    'ایده‌ها و مباحث درس را شاخه‌شاخه بچین. روی هر گره بزن، '
                    'بعد با دکمه‌های پایین فرزند یا هم‌سطح اضافه کن.',
                    style: TextStyle(fontSize: 13, height: 1.6)),
              ),
            ]),
          ),
          const SizedBox(height: 12),
          if (!loading && maps.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 60),
              child: Center(child: Text('هنوز نقشه‌ای نساختی 🌱')),
            ),
          for (var i = 0; i < maps.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: FadeSlideIn(
                index: i < 8 ? i : 0,
                child: Glass(
                  tint: palette[maps[i].id % palette.length],
                  onTap: () => _open(maps[i].id),
                  padding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
                  child: Row(children: [
                    IconBadge(Icons.hub_outlined,
                        palette[maps[i].id % palette.length],
                        size: 42),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(maps[i].title,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700)),
                            const SizedBox(height: 2),
                            Text(
                                [
                                  if (courseNames[maps[i].courseId] != null)
                                    courseNames[maps[i].courseId]!,
                                  '${faNum(maps[i].nodes)} گره',
                                  jalaliShort(maps[i].updated),
                                ].join(' • '),
                                style: const TextStyle(fontSize: 12)),
                          ]),
                    ),
                    PopupMenuButton<String>(
                      onSelected: (v) => _menu(maps[i], v),
                      itemBuilder: (_) => const [
                        PopupMenuItem(
                            value: 'rename', child: Text('تغییر نام')),
                        PopupMenuItem(
                            value: 'course', child: Text('اتصال به درس')),
                        PopupMenuItem(value: 'delete', child: Text('حذف')),
                      ],
                    ),
                  ]),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// ویرایشگر نقشه ذهنی: درخت افقی (ریشه سمت راست)
class MindMapEditor extends StatefulWidget {
  final int mapId;
  const MindMapEditor({super.key, required this.mapId});

  @override
  State<MindMapEditor> createState() => _MindMapEditorState();
}

// اندازه‌های چیدمان
const _nodeW = 150.0, _nodeH = 52.0, _gapX = 60.0, _gapY = 14.0, _pad = 40.0;

class _MindMapEditorState extends State<MindMapEditor> {
  _MNode? root;
  String title = '';
  _MNode? selected;
  Timer? _saveTimer;
  bool dirty = false;
  final _tc = TransformationController();

  // نتیجه چیدمان
  final Map<_MNode, Offset> _pos = {};
  final Map<_MNode, _MNode> _parent = {};
  Size _canvas = Size.zero;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final db = await AppDb.instance.db;
    final r = await db.query('mindmaps',
        where: 'id = ?', whereArgs: [widget.mapId], limit: 1);
    if (r.isEmpty) {
      if (mounted) Navigator.pop(context);
      return;
    }
    _MNode node;
    try {
      node = _MNode.fromJson(
          jsonDecode(r.first['data'] as String) as Map<String, dynamic>);
    } catch (_) {
      node = _MNode(r.first['title'] as String);
    }
    if (!mounted) return;
    setState(() {
      title = r.first['title'] as String;
      root = node;
      selected = node;
    });
  }

  /// ذخیره خودکار با کمی تأخیر
  void _changed() {
    dirty = true;
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 800), _save);
  }

  Future<void> _save() async {
    _saveTimer?.cancel();
    if (!dirty || root == null) return;
    dirty = false;
    await _updateMap(widget.mapId, {'data': jsonEncode(root!.toJson())});
  }

  @override
  void dispose() {
    _save();
    _tc.dispose();
    super.dispose();
  }

  /// چیدمان درخت: برگ‌ها پشت سر هم در ردیف‌ها، والد وسط فرزندانش
  void _layout() {
    _pos.clear();
    _parent.clear();
    if (root == null) return;
    var row = 0.0;
    var maxDepth = 0;
    final depthOf = <_MNode, int>{};
    double place(_MNode n, int depth) {
      depthOf[n] = depth;
      maxDepth = math.max(maxDepth, depth);
      final visible = n.collapsed ? const <_MNode>[] : n.kids;
      double y;
      if (visible.isEmpty) {
        y = row;
        row += _nodeH + _gapY;
      } else {
        final ys = <double>[];
        for (final k in visible) {
          _parent[k] = n;
          ys.add(place(k, depth + 1));
        }
        y = (ys.first + ys.last) / 2;
      }
      _pos[n] = Offset(0, y);
      return y;
    }

    place(root!, 0);
    // ریشه سمت راست (مناسب فارسی)، فرزندان به چپ
    for (final e in _pos.entries.toList()) {
      final d = depthOf[e.key]!;
      _pos[e.key] =
          Offset(_pad + (maxDepth - d) * (_nodeW + _gapX), _pad + e.value.dy);
    }
    _canvas = Size(_pad * 2 + (maxDepth + 1) * (_nodeW + _gapX) - _gapX,
        _pad * 2 + math.max(row - _gapY, _nodeH));
  }

  _MNode? _parentOf(_MNode n) {
    _MNode? find(_MNode cur) {
      for (final k in cur.kids) {
        if (identical(k, n)) return cur;
        final r = find(k);
        if (r != null) return r;
      }
      return null;
    }

    return root == null ? null : find(root!);
  }

  // ---------- کارها روی گره ----------
  Future<void> _addChild() async {
    final s = selected;
    if (s == null) return;
    final t = await _askText(context, 'گره فرزند');
    if (t == null || t.isEmpty) return;
    final n = _MNode(t, color: s == root ? s.kids.length + 1 : s.color);
    setState(() {
      s.kids.add(n);
      s.collapsed = false;
      selected = n;
    });
    _changed();
  }

  Future<void> _addSibling() async {
    final s = selected;
    if (s == null) return;
    final p = _parentOf(s);
    if (p == null) return _addChild(); // ریشه هم‌سطح ندارد
    final t = await _askText(context, 'گره هم‌سطح');
    if (t == null || t.isEmpty) return;
    final n = _MNode(t, color: s.color);
    setState(() {
      p.kids.insert(p.kids.indexOf(s) + 1, n);
      selected = n;
    });
    _changed();
  }

  Future<void> _rename() async {
    final s = selected;
    if (s == null) return;
    final t = await _askText(context, 'متن گره', s.text);
    if (t == null || t.isEmpty) return;
    setState(() => s.text = t);
    if (identical(s, root)) {
      title = t;
      await _updateMap(widget.mapId, {'title': t});
    }
    _changed();
  }

  Future<void> _delete() async {
    final s = selected;
    if (s == null) return;
    final p = _parentOf(s);
    if (p == null) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('ریشه حذف نمی‌شود؛ نامش را عوض کن')));
      return;
    }
    if (s.kids.isNotEmpty) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('این گره و همه زیرشاخه‌هایش حذف شود؟'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('انصراف')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('حذف')),
          ],
        ),
      );
      if (ok != true) return;
    }
    setState(() {
      p.kids.remove(s);
      selected = p;
    });
    _changed();
  }

  Future<void> _color() async {
    final s = selected;
    if (s == null) return;
    final c = await showModalBottomSheet<int>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Wrap(spacing: 12, runSpacing: 12, children: [
            for (var i = 0; i < palette.length; i++)
              GestureDetector(
                onTap: () => Navigator.pop(ctx, i),
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                      color: palette[i],
                      shape: BoxShape.circle,
                      border: Border.all(
                          width: s.color == i ? 3 : 0, color: Colors.white)),
                  child: s.color == i
                      ? const Icon(Icons.check, color: Colors.white)
                      : null,
                ),
              ),
          ]),
        ),
      ),
    );
    if (c == null) return;
    setState(() => s.color = c);
    _changed();
  }

  void _toggleCollapse() {
    final s = selected;
    if (s == null || s.kids.isEmpty) return;
    setState(() => s.collapsed = !s.collapsed);
    _changed();
  }

  @override
  Widget build(BuildContext context) {
    if (root == null) {
      return Scaffold(
          appBar: AppBar(title: Text(title)),
          body: const Center(child: CircularProgressIndicator()));
    }
    _layout();
    final s = selected;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          IconButton(
            tooltip: 'اندازه اول',
            icon: const Icon(Icons.center_focus_strong_outlined),
            onPressed: () => _tc.value = Matrix4.identity(),
          ),
        ],
      ),
      body: Column(children: [
        Expanded(
          child: InteractiveViewer(
            transformationController: _tc,
            constrained: false,
            minScale: .3,
            maxScale: 2.5,
            boundaryMargin: const EdgeInsets.all(400),
            child: GestureDetector(
              onTap: () => setState(() => selected = null),
              child: SizedBox(
                width: _canvas.width,
                height: _canvas.height,
                child: Stack(children: [
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _EdgePainter(
                          pos: Map.of(_pos),
                          parent: Map.of(_parent),
                          dark: dark),
                    ),
                  ),
                  for (final e in _pos.entries)
                    Positioned(
                      left: e.value.dx,
                      top: e.value.dy,
                      width: _nodeW,
                      height: _nodeH,
                      child: _NodeBox(
                        node: e.key,
                        isRoot: identical(e.key, root),
                        selected: identical(e.key, s),
                        onTap: () => setState(() => selected = e.key),
                        onDoubleTap: () {
                          selected = e.key;
                          _rename();
                        },
                      ),
                    ),
                ]),
              ),
            ),
          ),
        ),
        // نوار کارهای گره انتخاب‌شده
        SafeArea(
          top: false,
          child: Glass(
            radius: 0,
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            child: SizedBox(
              height: 52,
              child: s == null
                  ? const Center(child: Text('روی یک گره بزن'))
                  : ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        _btn(Icons.subdirectory_arrow_left, 'فرزند', _addChild),
                        _btn(Icons.playlist_add, 'هم‌سطح', _addSibling),
                        _btn(Icons.edit_outlined, 'نام', _rename),
                        _btn(Icons.palette_outlined, 'رنگ', _color),
                        if (s.kids.isNotEmpty)
                          _btn(
                              s.collapsed
                                  ? Icons.unfold_more
                                  : Icons.unfold_less,
                              s.collapsed ? 'باز کردن' : 'بستن',
                              _toggleCollapse),
                        if (!identical(s, root))
                          _btn(Icons.delete_outline, 'حذف', _delete),
                      ],
                    ),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _btn(IconData i, String label, VoidCallback f) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: TextButton.icon(
            onPressed: f, icon: Icon(i, size: 20), label: Text(label)),
      );
}

class _NodeBox extends StatelessWidget {
  final _MNode node;
  final bool isRoot, selected;
  final VoidCallback onTap, onDoubleTap;
  const _NodeBox(
      {required this.node,
      required this.isRoot,
      required this.selected,
      required this.onTap,
      required this.onDoubleTap});

  @override
  Widget build(BuildContext context) {
    final c = palette[node.color % palette.length];
    final dark = Theme.of(context).brightness == Brightness.dark;
    final hidden = node.collapsed ? node.kids.length : 0;
    return GestureDetector(
      onTap: onTap,
      onDoubleTap: onDoubleTap,
      child: Container(
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: isRoot
              ? c
              : Color.lerp(dark ? const Color(0xFF1C1F2A) : Colors.white, c,
                  dark ? .30 : .18),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
              color: selected ? Theme.of(context).colorScheme.primary : c,
              width: selected ? 3 : 1.4),
          boxShadow: selected
              ? [BoxShadow(color: c.withOpacity(.35), blurRadius: 12)]
              : null,
        ),
        child: Row(children: [
          Expanded(
            child: Text(node.text,
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: isRoot ? FontWeight.w800 : FontWeight.w600,
                    color: isRoot ? Colors.white : null)),
          ),
          if (hidden > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                  color: c, borderRadius: BorderRadius.circular(10)),
              child: Text('+${faNum(hidden)}',
                  style: const TextStyle(fontSize: 10, color: Colors.white)),
            ),
        ]),
      ),
    );
  }
}

/// خط‌های منحنی بین والد (راست) و فرزند (چپ)
class _EdgePainter extends CustomPainter {
  final Map<_MNode, Offset> pos;
  final Map<_MNode, _MNode> parent;
  final bool dark;
  _EdgePainter({required this.pos, required this.parent, required this.dark});

  @override
  void paint(Canvas canvas, Size size) {
    for (final e in parent.entries) {
      final c = pos[e.key], p = pos[e.value];
      if (c == null || p == null) continue;
      final from = Offset(p.dx, p.dy + _nodeH / 2); // لبه چپ والد
      final to = Offset(c.dx + _nodeW, c.dy + _nodeH / 2); // لبه راست فرزند
      final mid = (from.dx + to.dx) / 2;
      final path = Path()
        ..moveTo(from.dx, from.dy)
        ..cubicTo(mid, from.dy, mid, to.dy, to.dx, to.dy);
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round
        ..color =
            palette[e.key.color % palette.length].withOpacity(dark ? .7 : .55);
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(_EdgePainter old) => true;
}
