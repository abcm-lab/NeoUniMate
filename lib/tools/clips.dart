import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../db/app_db.dart';
import '../models/models.dart';
import '../utils/fa.dart';
import '../widgets/glass.dart';

/// جیب کلیپ‌بورد: متن‌های پرکاربرد (شماره دانشجویی، ایمیل، لینک‌ها) را نگه دار
class ClipsScreen extends StatelessWidget {
  const ClipsScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('جیب کلیپ‌بورد')),
      body: const ClipsBody());
}

/// بدنه کلیپ‌بورد بدون Scaffold
class ClipsBody extends StatefulWidget {
  const ClipsBody({super.key});

  @override
  State<ClipsBody> createState() => _ClipsBodyState();
}

class _ClipsBodyState extends State<ClipsBody>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  List<Clip> list = [];
  String q = ''; // جستجو

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final l = await AppDb.instance.clips();
    if (mounted) setState(() => list = l);
  }

  void _snack(String m) => ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(m), duration: const Duration(seconds: 1)));

  Future<void> _pasteNew() async {
    final d = await Clipboard.getData('text/plain');
    final t = d?.text?.trim() ?? '';
    if (t.isEmpty) {
      _snack('کلیپ‌بورد خالی است');
      return;
    }
    if (list.any((c) => c.text == t)) {
      _snack('این متن قبلاً ذخیره شده');
      return;
    }
    await AppDb.instance.saveClip(Clip(text: t, created: DateTime.now()));
    _load();
  }

  Future<void> _write() async {
    final c = TextEditingController();
    final r = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('متن جدید'),
        content:
            TextField(controller: c, autofocus: true, maxLines: 4, minLines: 1),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('انصراف')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, c.text.trim()),
              child: const Text('ذخیره')),
        ],
      ),
    );
    if (r == null || r.isEmpty) return;
    await AppDb.instance.saveClip(Clip(text: r, created: DateTime.now()));
    _load();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final cs = Theme.of(context).colorScheme;
    final shown = q.isEmpty
        ? list
        : list.where((c) => c.text.toLowerCase().contains(q)).toList();
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: Row(children: [
          Expanded(
            child: FilledButton.icon(
                onPressed: _pasteNew,
                icon: const Icon(Icons.content_paste, size: 18),
                label: const Text('ذخیره از کلیپ‌بورد')),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: FilledButton.tonalIcon(
                onPressed: _write,
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: const Text('نوشتن')),
          ),
        ]),
      ),
      if (list.length > 4)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: TextField(
            onChanged: (v) => setState(() => q = v.trim().toLowerCase()),
            decoration: const InputDecoration(
                isDense: true,
                hintText: 'جستجو در متن‌ها',
                prefixIcon: Icon(Icons.search)),
          ),
        ),
      Expanded(
        child: list.isEmpty
            ? const Padding(
                padding: EdgeInsets.all(32),
                child: Center(
                    child: Text(
                        'متنی را جایی کپی کن، بعد اینجا «ذخیره از کلیپ‌بورد» را بزن.\nبا یک لمس دوباره کپی می‌شود.',
                        textAlign: TextAlign.center)))
            : ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                itemCount: shown.length,
                itemBuilder: (_, i) => _tile(shown[i], cs),
              ),
      ),
    ]);
  }

  Widget _tile(Clip c, ColorScheme cs) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Glass(
          radius: 20,
          padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
          onTap: () async {
            await Clipboard.setData(ClipboardData(text: c.text));
            _snack('کپی شد');
          },
          child: Row(children: [
            IconBadge(c.pinned ? Icons.push_pin : Icons.notes,
                c.pinned ? palette[3] : palette[1],
                size: 36),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(c.text,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 15)),
                  const SizedBox(height: 2),
                  Text(jalaliShort(c.created),
                      style:
                          TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
                ],
              ),
            ),
            PopupMenuButton<int>(
              onSelected: (v) async {
                if (v == 1) {
                  await AppDb.instance.saveClip(Clip(
                      id: c.id,
                      text: c.text,
                      pinned: !c.pinned,
                      created: c.created));
                } else {
                  await AppDb.instance.deleteClip(c.id!);
                }
                _load();
              },
              itemBuilder: (_) => [
                PopupMenuItem(
                    value: 1,
                    child: Text(c.pinned ? 'برداشتن سنجاق' : 'سنجاق')),
                const PopupMenuItem(value: 2, child: Text('حذف')),
              ],
            ),
          ]),
        ),
      );
}
