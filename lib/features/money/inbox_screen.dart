import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../core/db/database.dart';
import '../../core/theme/yomi_theme.dart';
import 'money_repo.dart';
import 'money_screen.dart';

/// Bank transactions waiting for review. Swipe right to confirm, left to
/// reject, tap to pick a category (and a person for transfers).
class InboxScreen extends StatelessWidget {
  const InboxScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final s = scope.s;
    final repo = MoneyRepo(scope.db);
    return Scaffold(
      appBar: AppBar(title: Text(s.t('Inbox to review', 'للمراجعة'))),
      body: StreamBuilder(
        stream: repo.watchInbox(),
        builder: (context, snap) {
          final items = snap.data ?? const <Txn>[];
          if (items.isEmpty) {
            return Center(child: Text(s.t('All reviewed', 'كله اتراجع')));
          }
          return ListView(
            padding: const EdgeInsets.all(12),
            children: [
              Text(s.t('Swipe right to confirm, left to reject. Tap to edit.', 'اسحب يمين للتأكيد وشمال للرفض. اضغط للتعديل.'),
                  style: const TextStyle(fontSize: 13)),
              const SizedBox(height: 8),
              for (final t in items)
                Dismissible(
                  key: ValueKey(t.id),
                  background: _swipeBg(Icons.check, YomiColors.success, Alignment.centerLeft),
                  secondaryBackground: _swipeBg(Icons.close, YomiColors.alert, Alignment.centerRight),
                  onDismissed: (dir) => dir == DismissDirection.startToEnd ? repo.confirm(t.id) : repo.reject(t.id),
                  child: Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => _edit(context, t),
                      child: Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: TxnTile(txn: t)),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _swipeBg(IconData icon, Color color, Alignment align) => Container(
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(color: color.withValues(alpha: .25), borderRadius: BorderRadius.circular(16)),
        alignment: align,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Icon(icon, color: color),
      );

  Future<void> _edit(BuildContext context, Txn t) async {
    final scope = AppScope.of(context);
    final s = scope.s;
    final repo = MoneyRepo(scope.db);
    final cats = await repo.watchCategories().first;
    if (!context.mounted) return;
    int? categoryId = t.categoryId;
    int? personId = t.personId;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TxnTile(txn: t),
              const SizedBox(height: 8),
              Text(s.t('Category', 'الفئة'), style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final c in cats)
                    ChoiceChip(
                      label: Text(catName(c, scope.lang)),
                      selected: categoryId == c.id,
                      onSelected: (_) => setSheet(() => categoryId = c.id),
                    ),
                ],
              ),
              if (t.type == 'transferOut') ...[
                const SizedBox(height: 12),
                Text(s.t('Who was it sent to?', 'اتبعت لمين؟'), style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  children: [
                    for (final p in scope.profile.people)
                      ChoiceChip(
                        label: Text(p.name),
                        selected: personId == p.id,
                        onSelected: (_) => setSheet(() => personId = p.id),
                      ),
                    ChoiceChip(
                      label: Text(s.t('Someone else', 'حد تاني')),
                      selected: personId == null,
                      onSelected: (_) => setSheet(() => personId = null),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        repo.reject(t.id);
                        Navigator.pop(ctx);
                      },
                      child: Text(s.t('Reject', 'رفض')),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: () {
                        repo.confirm(t.id, categoryId: categoryId, personId: personId);
                        Navigator.pop(ctx);
                      },
                      child: Text(s.t('Confirm', 'تأكيد')),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
