import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/shell.dart';
import '../../core/db/database.dart';
import '../../core/theme/yomi_theme.dart';
import 'budget_math.dart';
import 'inbox_screen.dart';
import 'money_repo.dart';
import 'sms/parser_lab_screen.dart';
import 'sms/sms_bridge.dart';

String catName(Category c, String lang) => lang == 'ar' ? c.nameAr : c.nameEn;

class MoneyScreen extends StatefulWidget {
  const MoneyScreen({super.key});

  @override
  State<MoneyScreen> createState() => _MoneyScreenState();
}

class _MoneyScreenState extends State<MoneyScreen> with WidgetsBindingObserver {
  bool? _smsOn;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    SmsBridge.hasPermission().then((v) {
      if (mounted) setState(() => _smsOn = v);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final s = scope.s;
    final lang = scope.lang;
    final repo = MoneyRepo(scope.db);
    final now = DateTime.now();
    final monthStart = BudgetMath.monthStart(now);
    final nextMonth = DateTime(now.year, now.month + 1, 1);
    return SafeArea(
      child: StreamBuilder(
        stream: repo.watchBudgetChanges(),
        builder: (context, _) => FutureBuilder(
          future: repo.monthlyBudget(),
          builder: (context, budgetSnap) {
            final budget = budgetSnap.data ?? 0;
            return StreamBuilder(
              stream: repo.watchRange(monthStart, nextMonth),
              builder: (context, snap) {
                final txns = snap.data ?? const <Txn>[];
                final spentMonth = MoneyRepo.spent(txns);
                final spentToday = MoneyRepo.spentOnDay(txns, now);
                final allowance = MoneyRepo.todayAllowance(txns, budget, now);
                final alert = BudgetMath.alertLevel(spentMonth, budget);
                return ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(s.tabMoney, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
                        ),
                        IconButton(
                          tooltip: s.t('Add expense', 'إضافة مصروف'),
                          icon: const Icon(Icons.add_circle_outline),
                          onPressed: () => showAddTxnSheet(context),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    _Hero(
                      leftToday: budget == 0 ? null : allowance - spentToday,
                      spentToday: spentToday,
                      spentMonth: spentMonth,
                      budget: budget,
                    ),
                    if (alert != null) ...[
                      const SizedBox(height: 10),
                      _AlertBanner(level: alert),
                    ],
                    if (budget == 0) ...[
                      const SizedBox(height: 12),
                      SectionCard(
                        color: YomiColors.money,
                        title: s.t('Set your monthly budget', 'حدد ميزانيتك الشهرية'),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(s.t('Yomi then shows how much you can spend each day.', 'يومي هيوريك تقدر تصرف قد إيه كل يوم.')),
                            const SizedBox(height: 10),
                            FilledButton(onPressed: () => editBudget(context), child: Text(s.t('Set budget', 'حدد الميزانية'))),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    StreamBuilder(
                      stream: repo.watchInbox(),
                      builder: (context, inbox) {
                        final n = inbox.data?.length ?? 0;
                        return SectionCard(
                          color: YomiColors.money,
                          title: s.t('Inbox to review', 'للمراجعة'),
                          trailing: Text('$n'),
                          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const InboxScreen())),
                          child: Text(
                            n == 0
                                ? s.t('Nothing to review', 'مفيش حاجة للمراجعة')
                                : s.t('$n bank messages waiting. Swipe to confirm or reject.', '$n رسالة بنك مستنية. اسحب للتأكيد أو الرفض.'),
                          ),
                        );
                      },
                    ),
                    if (SmsBridge.supported && _smsOn == false) ...[
                      const SizedBox(height: 12),
                      SectionCard(
                        color: YomiColors.money,
                        title: s.t('Read bank SMS automatically', 'اقرأ رسائل البنك تلقائيًا'),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(s.t(
                              'Only messages from your bank (ADCB) are read. Everything else is ignored and never stored.',
                              'بنقرأ رسائل البنك (ADCB) بس. أي رسالة تانية بتتجاهل ومبتتحفظش.',
                            )),
                            const SizedBox(height: 10),
                            FilledButton(
                              onPressed: () async {
                                final ok = await SmsBridge.requestPermission();
                                setState(() => _smsOn = ok);
                                if (ok) {
                                  final r = await SmsBridge(repo).importHistory();
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                                      content: Text(s.t('Imported ${r.added} transactions from the last 60 days',
                                          'اتضاف ${r.added} عملية من آخر 60 يوم')),
                                    ));
                                  }
                                } else if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                                    content: Text(s.t(
                                      'Permission denied. If Android blocks it, open App info > ⋮ > Allow restricted settings.',
                                      'الإذن اترفض. لو أندرويد منعه، افتح معلومات التطبيق > ⋮ > السماح بالإعدادات المقيدة.',
                                    )),
                                  ));
                                }
                              },
                              child: Text(s.t('Allow SMS access', 'السماح بقراءة الرسائل')),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    _CategoryBars(txns: txns, lang: lang),
                    const SizedBox(height: 12),
                    SectionCard(
                      color: YomiColors.money,
                      title: s.t('This month', 'الشهر ده'),
                      child: txns.isEmpty
                          ? Text(s.t('No transactions yet', 'لسه مفيش عمليات'))
                          : Column(children: [for (final t in txns.take(30)) TxnTile(txn: t)]),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      children: [
                        OutlinedButton(onPressed: () => editBudget(context), child: Text(s.t('Budget', 'الميزانية'))),
                        OutlinedButton(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(builder: (_) => ParserLabScreen(profile: scope.profile)),
                          ),
                          child: Text(s.t('SMS parser lab', 'معمل قراءة الرسائل')),
                        ),
                      ],
                    ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.leftToday, required this.spentToday, required this.spentMonth, required this.budget});
  final int? leftToday;
  final int spentToday, spentMonth, budget;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final scheme = Theme.of(context).colorScheme;
    final on = scheme.onPrimary;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: scheme.primary, borderRadius: BorderRadius.circular(18)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(leftToday == null ? s.t('Spent today', 'مصروف اليوم') : s.t('Left today', 'المتبقي اليوم'),
                    style: TextStyle(color: on.withValues(alpha: .85), fontSize: 13)),
                Text(
                  '${formatMinor(leftToday ?? spentToday)} AED',
                  style: TextStyle(color: on, fontSize: 24, fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(s.t('This month', 'الشهر ده'), style: TextStyle(color: on.withValues(alpha: .85), fontSize: 13)),
              Text(formatMinor(spentMonth), style: TextStyle(color: on, fontWeight: FontWeight.w700, fontSize: 17)),
              if (budget > 0)
                Text('${s.t('of', 'من')} ${formatMinor(budget)} · ${(BudgetMath.usage(spentMonth, budget) * 100).round()}%',
                    style: TextStyle(color: on.withValues(alpha: .85), fontSize: 12)),
            ],
          ),
        ],
      ),
    );
  }
}

class _AlertBanner extends StatelessWidget {
  const _AlertBanner({required this.level});
  final int level;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final over = level >= 100;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: (over ? YomiColors.alert : YomiColors.gold).withValues(alpha: .18),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        over
            ? s.t('You have passed your monthly budget.', 'عديت ميزانية الشهر.')
            : s.t('You have used 80% of your monthly budget.', 'استخدمت 80% من ميزانية الشهر.'),
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
    );
  }
}

class _CategoryBars extends StatelessWidget {
  const _CategoryBars({required this.txns, required this.lang});
  final List<Txn> txns;
  final String lang;

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final byCat = MoneyRepo.spentByCategory(txns);
    return StreamBuilder(
      stream: MoneyRepo(scope.db).watchCategories(),
      builder: (context, snap) {
        final cats = snap.data ?? const <Category>[];
        final rows = <Widget>[];
        final maxSpent = byCat.values.fold(0, (a, b) => a > b ? a : b);
        for (final c in cats) {
          final spent = byCat[c.id] ?? 0;
          if (spent <= 0 && c.monthlyBudgetMinor == null) continue;
          final limit = c.monthlyBudgetMinor ?? 0;
          final frac = limit > 0 ? (spent / limit).clamp(0.0, 1.0) : (maxSpent == 0 ? 0.0 : spent / maxSpent);
          final hot = limit > 0 && spent >= limit * .8;
          rows.add(Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(child: Text(catName(c, lang))),
                    Text(limit > 0 ? '${formatMinor(spent)} / ${formatMinor(limit)}' : formatMinor(spent)),
                  ],
                ),
                const SizedBox(height: 4),
                LinearProgressIndicator(
                  value: frac,
                  minHeight: 7,
                  borderRadius: BorderRadius.circular(9),
                  color: hot ? Theme.of(context).colorScheme.secondary : Color(c.color),
                ),
              ],
            ),
          ));
        }
        final uncategorised = byCat[null] ?? 0;
        return SectionCard(
          color: YomiColors.money,
          title: scope.s.t('By category', 'حسب الفئة'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (rows.isEmpty) Text(scope.s.t('Spending by category shows here.', 'المصروف حسب الفئة هيظهر هنا.')),
              ...rows,
              if (uncategorised > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text('${scope.s.t('No category', 'بدون فئة')}: ${formatMinor(uncategorised)}', style: const TextStyle(fontSize: 13)),
                ),
            ],
          ),
        );
      },
    );
  }
}

class TxnTile extends StatelessWidget {
  const TxnTile({super.key, required this.txn});
  final Txn txn;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final t = txn;
    final d = t.occurredAt;
    final when = '${d.day}/${d.month} ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    final title = t.merchantDisplay ?? _typeLabel(t.type, s.lang);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text([
        when,
        if (t.cardLast4 != null) '•• ${t.cardLast4}',
        if (t.status == 'inbox') s.t('to review', 'للمراجعة'),
        if (t.pending) s.t('pending', 'قيد الانتظار'),
      ].join(' · ')),
      trailing: Text(
        '${formatMinor(t.amountMinor, showSign: true)} ${t.currency}',
        style: TextStyle(
          fontWeight: FontWeight.w700,
          color: t.amountMinor > 0 ? YomiColors.success : null,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

String _typeLabel(String type, String lang) {
  const en = {'purchase': 'Purchase', 'refund': 'Refund', 'deposit': 'Deposit', 'withdrawal': 'Cash withdrawal', 'transferOut': 'Transfer', 'transferIn': 'Transfer in', 'salary': 'Salary'};
  const ar = {'purchase': 'شراء', 'refund': 'استرداد', 'deposit': 'إيداع', 'withdrawal': 'سحب نقدي', 'transferOut': 'تحويل', 'transferIn': 'تحويل وارد', 'salary': 'راتب'};
  return (lang == 'ar' ? ar : en)[type] ?? type;
}

/// Parses "1,234.5" to minor units; null if invalid.
int? parseAmount(String text) {
  final m = RegExp(r'^\s*(\d{1,9})(?:[.,](\d{1,2}))?\s*$').firstMatch(text.replaceAll(',', '').replaceAll('٫', '.'));
  if (m == null) return null;
  return int.parse(m.group(1)!) * 100 + int.parse((m.group(2) ?? '0').padRight(2, '0'));
}

Future<void> editBudget(BuildContext context) async {
  final scope = AppScope.of(context);
  final s = scope.s;
  final repo = MoneyRepo(scope.db);
  final current = await repo.monthlyBudget();
  if (!context.mounted) return;
  final ctl = TextEditingController(text: current == 0 ? '' : (current ~/ 100).toString());
  final value = await showDialog<int>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(s.t('Monthly budget (AED)', 'الميزانية الشهرية (درهم)')),
      content: TextField(controller: ctl, keyboardType: const TextInputType.numberWithOptions(decimal: true), autofocus: true),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: Text(s.cancel)),
        FilledButton(onPressed: () => Navigator.pop(ctx, parseAmount(ctl.text)), child: Text(s.t('Save', 'حفظ'))),
      ],
    ),
  );
  if (value != null) await repo.setMonthlyBudget(value);
}

Future<void> showAddTxnSheet(BuildContext context, {int? amountMinor, String? merchant}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => AddTxnSheet(initialAmount: amountMinor, initialMerchant: merchant),
  );
}

class AddTxnSheet extends StatefulWidget {
  const AddTxnSheet({super.key, this.initialAmount, this.initialMerchant});
  final int? initialAmount;
  final String? initialMerchant;

  @override
  State<AddTxnSheet> createState() => _AddTxnSheetState();
}

class _AddTxnSheetState extends State<AddTxnSheet> {
  late final _amount = TextEditingController(text: widget.initialAmount == null ? '' : formatMinor(widget.initialAmount!).replaceAll(',', ''));
  late final _merchant = TextEditingController(text: widget.initialMerchant ?? '');
  bool _income = false;
  int? _categoryId;

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final s = scope.s;
    final repo = MoneyRepo(scope.db);
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(context).viewInsets.bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SegmentedButton<bool>(
            segments: [
              ButtonSegment(value: false, label: Text(s.t('Expense', 'مصروف'))),
              ButtonSegment(value: true, label: Text(s.t('Income', 'دخل'))),
            ],
            selected: {_income},
            onSelectionChanged: (v) => setState(() => _income = v.first),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('amount'),
            controller: _amount,
            autofocus: widget.initialAmount == null,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
            decoration: InputDecoration(labelText: s.t('Amount (AED)', 'المبلغ (درهم)')),
          ),
          const SizedBox(height: 10),
          TextField(controller: _merchant, decoration: InputDecoration(labelText: s.t('Where / what', 'فين / إيه'))),
          const SizedBox(height: 10),
          StreamBuilder(
            stream: repo.watchCategories(),
            builder: (context, snap) => Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final c in snap.data ?? const <Category>[])
                  ChoiceChip(
                    label: Text(catName(c, scope.lang)),
                    selected: _categoryId == c.id,
                    onSelected: (_) => setState(() => _categoryId = c.id),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.secondary,
              foregroundColor: YomiColors.inkLight,
              minimumSize: const Size.fromHeight(50),
            ),
            onPressed: () async {
              final amount = parseAmount(_amount.text);
              if (amount == null || amount == 0) return;
              await repo.addManual(
                amountMinor: amount,
                type: _income ? 'deposit' : 'purchase',
                merchant: _merchant.text,
                categoryId: _categoryId,
              );
              if (context.mounted) Navigator.pop(context);
            },
            child: Text(s.t('Save', 'حفظ'), style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }
}
