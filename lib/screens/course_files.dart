import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';

import '../db/app_db.dart';
import '../models/models.dart';
import '../services/backup.dart';
import '../utils/fa.dart';
import '../widgets/glass.dart';
import 'terms_screen.dart' show confirmDelete;

const _imageExt = {'jpg', 'jpeg', 'png', 'webp', 'gif', 'bmp'};
const _textExt = {
  'txt',
  'md',
  'csv',
  'json',
  'xml',
  'log',
  'py',
  'c',
  'h',
  'cpp',
  'cs',
  'java',
  'dart',
  'js',
  'ts',
  'html',
  'css',
  'sql',
  'kt',
  'php',
  'ini',
  'yaml',
};

/// اندازه فایل به شکل خوانا
String fileSize(int b) {
  if (b < 1024) return '${faNum(b)} بایت';
  if (b < 1048576) return '${faNum((b / 1024).toStringAsFixed(0))} کیلوبایت';
  return '${faNum((b / 1048576).toStringAsFixed(1))} مگابایت';
}

(IconData, Color) fileLook(String ext) {
  if (_imageExt.contains(ext)) return (Icons.image_outlined, palette[2]);
  if (ext == 'pdf') return (Icons.picture_as_pdf_outlined, palette[0]);
  if (_textExt.contains(ext)) return (Icons.description_outlined, palette[4]);
  if (['doc', 'docx'].contains(ext)) {
    return (Icons.article_outlined, palette[5]);
  }
  if (['ppt', 'pptx'].contains(ext)) {
    return (Icons.slideshow_outlined, palette[1]);
  }
  if (['xls', 'xlsx'].contains(ext)) {
    return (Icons.grid_on_outlined, palette[3]);
  }
  if (['zip', 'rar', '7z'].contains(ext)) {
    return (Icons.folder_zip_outlined, palette[6]);
  }
  return (Icons.insert_drive_file_outlined, palette[7]);
}

Future<Directory> _filesDir() => Backup.filesDir();

/// کپی فایل‌های انتخاب‌شده در پوشه برنامه و ثبت در پایگاه داده.
/// خروجی: (تعداد موفق، تعداد ناموفق)
Future<(int, int)> importPicked(List<PlatformFile> picked, int courseId,
    {String folder = ''}) async {
  final dir = await _filesDir();
  var ok = 0, fail = 0;
  for (final pf in picked) {
    try {
      final safe = pf.name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
      final dest =
          p.join(dir.path, '${DateTime.now().microsecondsSinceEpoch}_$safe');
      final out = File(dest);
      if (pf.path != null && await File(pf.path!).exists()) {
        await File(pf.path!).copy(dest);
      } else if (pf.readStream != null) {
        final sink = out.openWrite();
        await sink.addStream(pf.readStream!);
        await sink.close();
      } else if (pf.bytes != null) {
        await out.writeAsBytes(pf.bytes!, flush: true);
      } else {
        fail++;
        continue;
      }
      await AppDb.instance.addFile(CourseFile(
          courseId: courseId,
          name: pf.name,
          path: dest,
          size: await out.length(),
          added: DateTime.now(),
          folder: folder));
      ok++;
    } catch (_) {
      fail++;
    }
  }
  return (ok, fail);
}

Future<void> shareFile(CourseFile f) =>
    Share.shareXFiles([XFile(f.path, name: f.name)],
        fileNameOverrides: [f.name]);

/// بخش «فایل‌ها» در صفحه درس
class FilesSection extends StatefulWidget {
  final int courseId;
  const FilesSection({super.key, required this.courseId});

  @override
  State<FilesSection> createState() => _FilesSectionState();
}

class _FilesSectionState extends State<FilesSection> {
  List<CourseFile> files = [];
  bool busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final f = await AppDb.instance.filesOf(widget.courseId);
    if (mounted) setState(() => files = f);
  }

  /// انتخاب چند فایل و کپی آن‌ها در پوشه برنامه.
  /// بعضی برنامه‌ها (مثل Drive یا Downloads) مسیر واقعی نمی‌دهند؛
  /// برای همین اگر مسیر نبود، محتوا به‌صورت جریان (stream) خوانده می‌شود.
  Future<void> _add() async {
    FilePickerResult? r;
    try {
      r = await FilePicker.platform
          .pickFiles(allowMultiple: true, withReadStream: true);
    } catch (e) {
      _msg('انتخاب فایل باز نشد: $e');
      return;
    }
    if (r == null || r.files.isEmpty) return;
    setState(() => busy = true);
    var ok = 0, fail = 0;
    try {
      final n = await importPicked(r.files, widget.courseId);
      ok = n.$1;
      fail = n.$2;
    } finally {
      if (mounted) setState(() => busy = false);
    }
    _msg(fail == 0
        ? '${faNum(ok)} فایل اضافه شد'
        : '${faNum(ok)} فایل اضافه شد، ${faNum(fail)} فایل خطا داشت');
    _load();
  }

  void _msg(String t) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));
  }

  Future<void> _delete(CourseFile f) async {
    if (!await confirmDelete(context, '«${f.name}» حذف شود؟')) return;
    await AppDb.instance.deleteFileRow(f.id!);
    // فایل اصلی فقط وقتی پاک می‌شود که درس دیگری به آن لینک نداشته باشد
    final stillUsed =
        (await AppDb.instance.allFiles()).any((x) => x.$1.path == f.path);
    if (!stillUsed) {
      try {
        await File(f.path).delete();
      } catch (_) {}
    }
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.only(top: 16),
        child: Row(children: [
          const Expanded(
              child: Text('فایل‌ها و جزوه‌ها',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
          if (busy)
            const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2)),
          TextButton.icon(
              onPressed: busy ? null : _add,
              icon: const Icon(Icons.attach_file),
              label: const Text('افزودن')),
        ]),
      ),
      if (files.isEmpty)
        const Padding(
            padding: EdgeInsets.all(12),
            child: Text('PDF، عکس تخته، جزوه، فایل کد...')),
      for (final f in files)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Glass(
            padding: const EdgeInsets.all(10),
            radius: 18,
            onTap: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => FileViewerScreen(file: f))),
            child: Row(children: [
              IconBadge(fileLook(f.ext).$1, fileLook(f.ext).$2, size: 40),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(f.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                      Text('${fileSize(f.size)} · ${jalaliShort(f.added)}',
                          style: Theme.of(context).textTheme.bodySmall),
                    ]),
              ),
              IconButton(
                  tooltip: 'ارسال / باز کردن با…',
                  icon: const Icon(Icons.ios_share, size: 20),
                  onPressed: () => shareFile(f)),
              IconButton(
                  tooltip: 'حذف',
                  icon: const Icon(Icons.delete_outline, size: 20),
                  onPressed: () => _delete(f)),
            ]),
          ),
        ),
    ]);
  }
}

/// نمایش فایل: عکس (با بزرگ‌نمایی) و متن/کد داخل برنامه؛ بقیه با برنامه دیگر
class FileViewerScreen extends StatelessWidget {
  final CourseFile file;
  const FileViewerScreen({super.key, required this.file});

  @override
  Widget build(BuildContext context) {
    final f = File(file.path);
    Widget body;
    if (!f.existsSync()) {
      body = const Center(child: Text('فایل پیدا نشد'));
    } else if (_imageExt.contains(file.ext)) {
      body =
          InteractiveViewer(maxScale: 6, child: Center(child: Image.file(f)));
    } else if (_textExt.contains(file.ext)) {
      final text = utf8.decode(f.readAsBytesSync(), allowMalformed: true);
      final rtl = RegExp(r'[\u0600-\u06FF]')
          .hasMatch(text.length > 300 ? text.substring(0, 300) : text);
      body = SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: SelectableText(text,
            textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
            style: TextStyle(
                fontFamily: rtl ? null : 'monospace',
                fontSize: 14,
                height: 1.6)),
      );
    } else {
      final look = fileLook(file.ext);
      body = Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            IconBadge(look.$1, look.$2, size: 72),
            const SizedBox(height: 16),
            Text(file.name, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            const Text(
                'این نوع فایل داخل برنامه باز نمی‌شود.\nبا یک برنامه دیگر بازش کن.',
                textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton.icon(
                onPressed: () => shareFile(file),
                icon: const Icon(Icons.open_in_new),
                label: const Text('باز کردن با…')),
          ]),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(file.name, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
              icon: const Icon(Icons.ios_share),
              onPressed: () => shareFile(file)),
        ],
      ),
      body: body,
    );
  }
}
