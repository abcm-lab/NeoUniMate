import 'package:flutter/material.dart';

import '../settings.dart';

/// شخصی‌سازی خانه: بکش و رها کن برای ترتیب، کلید برای نمایش
class DashCustomizeScreen extends StatelessWidget {
  const DashCustomizeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appSettings,
      builder: (context, _) {
        final order = appSettings.dashOrder;
        final hidden = appSettings.dashHidden;
        return Scaffold(
          appBar: AppBar(title: const Text('شخصی‌سازی خانه'), actions: [
            TextButton(
              onPressed: () => appSettings.setDashboard(
                  order: AppSettings.dashSections.keys.toList(), hidden: {}),
              child: const Text('پیش‌فرض'),
            ),
          ]),
          body: Column(children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('برای جابه‌جایی، دستگیره ≡ را نگه دار و بکش.'),
            ),
            Expanded(
              child: ReorderableListView(
                buildDefaultDragHandles: false,
                padding: const EdgeInsets.only(bottom: 90),
                onReorder: (a, b) {
                  final l = [...order];
                  if (b > a) b--;
                  l.insert(b, l.removeAt(a));
                  appSettings.setDashboard(order: l);
                },
                children: [
                  for (final (i, id) in order.indexed)
                    Card(
                      key: ValueKey(id),
                      margin: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 4),
                      child: ListTile(
                        leading: ReorderableDragStartListener(
                            index: i, child: const Icon(Icons.drag_handle)),
                        title: Text(AppSettings.dashSections[id]!),
                        trailing: Switch(
                          value: !hidden.contains(id),
                          onChanged: (v) {
                            final h = {...hidden};
                            v ? h.remove(id) : h.add(id);
                            appSettings.setDashboard(hidden: h);
                          },
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ]),
        );
      },
    );
  }
}
