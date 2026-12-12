import 'package:flutter/material.dart';

import '../settings.dart';

/// برگه تنظیمات مخصوص هر تب (دکمه بالای هر تب)
Future<void> showTabSettings(BuildContext context, String tab) =>
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (_) => ListenableBuilder(
        listenable: appSettings,
        builder: (ctx, _) {
          final s = appSettings;
          final children = switch (tab) {
            'courses' => <Widget>[
                _title('تنظیمات درس‌ها'),
                ListTile(
                  title: const Text('مرتب‌سازی درس‌ها'),
                  subtitle: SegmentedButton<int>(
                    segments: const [
                      ButtonSegment(value: 0, label: Text('ترتیب ثبت')),
                      ButtonSegment(value: 1, label: Text('نام')),
                      ButtonSegment(value: 2, label: Text('واحد')),
                    ],
                    selected: {s.courseSort},
                    onSelectionChanged: (v) =>
                        s.setPref('course_sort', v.first),
                  ),
                ),
                SwitchListTile(
                  title: const Text('نمایش نوار غیبت روی کارت درس'),
                  value: s.courseShowAbsence,
                  onChanged: (v) => s.setPref('course_abs', v),
                ),
              ],
            'schedule' => <Widget>[
                _title('تنظیمات برنامه'),
                ListTile(
                  title: const Text('نمای پیش‌فرض'),
                  subtitle: SegmentedButton<int>(
                    segments: const [
                      ButtonSegment(value: 0, label: Text('هفتگی')),
                      ButtonSegment(value: 1, label: Text('تقویم ماهانه')),
                    ],
                    selected: {s.scheduleView},
                    onSelectionChanged: (v) => s.setPref('sched_view', v.first),
                  ),
                ),
                SwitchListTile(
                  title: const Text('پنهان کردن جمعه در برنامه هفتگی'),
                  value: s.scheduleHideFriday,
                  onChanged: (v) => s.setPref('sched_nofri', v),
                ),
              ],
            _ => <Widget>[
                _title('تنظیمات ابزارها'),
                SwitchListTile(
                  title: const Text('نمایش فشرده (بدون توضیح)'),
                  subtitle: const Text('کاشی‌های کوچک‌تر، ابزار بیشتر در صفحه'),
                  value: s.toolsCompact,
                  onChanged: (v) => s.setPref('tools_compact', v),
                ),
              ],
          };
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Column(mainAxisSize: MainAxisSize.min, children: children),
            ),
          );
        },
      ),
    );

Widget _title(String t) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Text(t,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
      ),
    );
