import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../money/money_screen.dart';
import '../plan/plan_screen.dart';

/// Quick capture. Voice-to-items (speech + AI) replaces this in the next
/// build of Phase 1; for now it offers the two fastest manual captures.
Future<void> showVoiceSheet(BuildContext context) {
  final scope = AppScope.of(context);
  final s = scope.s;
  return showModalBottomSheet<void>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(s.t('Quick capture', 'تسجيل سريع'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
            const SizedBox(height: 4),
            Text(s.t('Voice notes arrive in the next update.', 'الملاحظات الصوتية جاية في التحديث الجاي.'), style: const TextStyle(fontSize: 13)),
            const SizedBox(height: 12),
            ListTile(
              leading: const Icon(Icons.payments_outlined),
              title: Text(s.t('Add an expense', 'إضافة مصروف')),
              onTap: () {
                Navigator.pop(ctx);
                showAddTxnSheet(context);
              },
            ),
            ListTile(
              leading: const Icon(Icons.check_box_outlined),
              title: Text(s.t('Add a task', 'إضافة مهمة')),
              onTap: () async {
                Navigator.pop(ctx);
                final ctl = TextEditingController();
                final title = await showDialog<String>(
                  context: context,
                  builder: (d) => AlertDialog(
                    title: Text(s.t('New task', 'مهمة جديدة')),
                    content: TextField(controller: ctl, autofocus: true),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(d), child: Text(s.cancel)),
                      FilledButton(onPressed: () => Navigator.pop(d, ctl.text.trim()), child: Text(s.add)),
                    ],
                  ),
                );
                if (title != null && title.isNotEmpty) await TasksRepo(scope.db).add(title);
              },
            ),
          ],
        ),
      ),
    ),
  );
}
