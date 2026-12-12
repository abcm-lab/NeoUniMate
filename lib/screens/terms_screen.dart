import 'package:flutter/material.dart';

import '../db/app_db.dart';
import '../models/models.dart';
import '../utils/fa.dart';
import '../widgets/jalali_picker.dart';

/// فهرست ترم‌ها؛ ترم جاری با تیک مشخص است. ترم‌های قبلی = آرشیو
class TermsScreen extends StatefulWidget {
  const TermsScreen({super.key});

  @override
  State<TermsScreen> createState() => _TermsScreenState();
}

class _TermsScreenState extends State<TermsScreen> {
  List<Term> terms = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final t = await AppDb.instance.terms();
    if (mounted) setState(() => terms = t);
  }

  Future<void> _edit([Term? t]) async {
    final saved = await Navigator.push<bool>(
        context, MaterialPageRoute(builder: (_) => TermForm(term: t)));
    if (saved == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('ترم‌ها')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(),
        icon: const Icon(Icons.add),
        label: const Text('ترم جدید'),
      ),
      body: terms.isEmpty
          ? const Center(child: Text('اولین ترمت رو بساز 🎓'))
          : ListView(
              padding: const EdgeInsets.only(bottom: 90),
              children: [
                ...terms.where((t) => !t.archived).map(_card),
                if (terms.any((t) => t.archived))
                  ExpansionTile(
                    leading: const Icon(Icons.inventory_2_outlined),
                    title: Text(
                        'بایگانی (${faNum(terms.where((t) => t.archived).length)})'),
                    children:
                        terms.where((t) => t.archived).map(_card).toList(),
                  ),
              ],
            ),
    );
  }

  Widget _card(Term t) {
    final dates = [
      if (t.startDate != null) 'از ${jalaliShort(t.startDate!)}',
      if (t.endDate != null) 'تا ${jalaliShort(t.endDate!)}',
    ].join(' ');
    return Opacity(
      opacity: t.archived ? .7 : 1,
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: ListTile(
          leading: Icon(
              t.isActive
                  ? Icons.check_circle
                  : t.archived
                      ? Icons.inventory_2_outlined
                      : Icons.radio_button_unchecked,
              color: t.isActive ? Theme.of(context).colorScheme.primary : null),
          title: Text(t.name),
          subtitle: Text([
            if (t.description?.isNotEmpty == true) t.description!,
            if (dates.isNotEmpty) dates,
          ].join('\n')),
          onTap: () => _edit(t),
          trailing: PopupMenuButton<String>(
            onSelected: (v) async {
              final db = AppDb.instance;
              if (v == 'active') {
                if (t.archived) await db.setArchived(t.id!, false);
                await db.setActiveTerm(t.id!);
              } else if (v == 'archive') {
                await db.setArchived(t.id!, true);
              } else if (v == 'unarchive') {
                await db.setArchived(t.id!, false);
              } else if (v == 'delete') {
                if (!mounted) return;
                final ok = await confirmDelete(
                    context, 'ترم «${t.name}» و همه درس‌هایش حذف شود؟');
                if (ok) await db.deleteTerm(t.id!);
              }
              _load();
            },
            itemBuilder: (_) => [
              if (!t.isActive)
                const PopupMenuItem(
                    value: 'active', child: Text('ترم جاری شود')),
              if (!t.isActive && !t.archived)
                const PopupMenuItem(value: 'archive', child: Text('بایگانی')),
              if (t.archived)
                const PopupMenuItem(
                    value: 'unarchive', child: Text('خارج کردن از بایگانی')),
              const PopupMenuItem(value: 'delete', child: Text('حذف')),
            ],
          ),
        ),
      ),
    );
  }
}

class TermForm extends StatefulWidget {
  final Term? term;
  const TermForm({super.key, this.term});

  @override
  State<TermForm> createState() => _TermFormState();
}

class _TermFormState extends State<TermForm> {
  final _key = GlobalKey<FormState>();
  late final name = TextEditingController(text: widget.term?.name);
  late final desc = TextEditingController(text: widget.term?.description);
  late final field = TextEditingController(text: widget.term?.field);
  late final degree = TextEditingController(text: widget.term?.degree);
  late DateTime? start = widget.term?.startDate;
  late DateTime? end = widget.term?.endDate;

  Future<DateTime?> _pick(DateTime? initial) =>
      showJalaliDatePicker(context, initial: initial);

  Future<void> _save() async {
    if (!_key.currentState!.validate()) return;
    final isFirst = (await AppDb.instance.terms()).isEmpty;
    final id = await AppDb.instance.saveTerm(Term(
      id: widget.term?.id,
      name: name.text.trim(),
      description: desc.text.trim(),
      field: field.text.trim(),
      degree: degree.text.trim(),
      startDate: start,
      endDate: end,
      isActive: widget.term?.isActive ?? false,
      archived: widget.term?.archived ?? false,
    ));
    // اولین ترم خودکار ترم جاری می‌شود
    if (isFirst) await AppDb.instance.setActiveTerm(id);
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar:
          AppBar(title: Text(widget.term == null ? 'ترم جدید' : 'ویرایش ترم')),
      body: Form(
        key: _key,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: name,
              decoration: const InputDecoration(
                  labelText: 'نام ترم *', hintText: 'مثلاً ترم اول'),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'نام ترم لازم است' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
                controller: desc,
                decoration: const InputDecoration(labelText: 'توضیحات')),
            const SizedBox(height: 12),
            TextFormField(
                controller: field,
                decoration: const InputDecoration(
                    labelText: 'رشته', hintText: 'کامپیوتر - نرم‌افزار')),
            const SizedBox(height: 12),
            TextFormField(
                controller: degree,
                decoration: const InputDecoration(
                    labelText: 'مقطع', hintText: 'کاردانی')),
            const SizedBox(height: 16),
            _dateTile('تاریخ شروع (اختیاری)', start, (d) => start = d),
            _dateTile('تاریخ پایان (اختیاری)', end, (d) => end = d),
            const SizedBox(height: 24),
            FilledButton.icon(
                onPressed: _save,
                icon: const Icon(Icons.save),
                label: const Text('ذخیره')),
          ],
        ),
      ),
    );
  }

  Widget _dateTile(
          String label, DateTime? value, void Function(DateTime?) set) =>
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.event),
        title: Text(label),
        subtitle: Text(value == null ? 'نامشخص' : jalaliShort(value)),
        trailing: value == null
            ? null
            : IconButton(
                icon: const Icon(Icons.clear),
                onPressed: () => setState(() => set(null))),
        onTap: () async {
          final d = await _pick(value);
          if (d != null) setState(() => set(d));
        },
      );
}

/// دیالوگ تأیید حذف (در همه صفحه‌ها استفاده می‌شود)
Future<bool> confirmDelete(BuildContext context, String text) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (_) => AlertDialog(
      title: const Text('حذف'),
      content: Text(text),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('انصراف')),
        FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('حذف')),
      ],
    ),
  );
  return r ?? false;
}
