import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/shell.dart';
import '../../core/db/database.dart';
import '../../core/theme/yomi_theme.dart';
import '../deen/azkar.dart';
import '../deen/deen_screen.dart';
import '../deen/prayer_service.dart';
import '../money/budget_math.dart';
import '../money/money_repo.dart';
import '../plan/plan_screen.dart';
import '../settings/settings_screen.dart';

/// First screen in the morning: prayer, top 3, azkar, money, people.
class TodayScreen extends StatelessWidget {
  const TodayScreen({super.key, required this.onOpenTab});
  final ValueChanged<int> onOpenTab;

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final s = scope.s;
    final lang = scope.lang;
    final now = DateTime.now();
    final date = DateFormat('EEEE d MMMM', lang).format(now);
    final header = [
      Row(
        children: [
          Expanded(
            child: Text(s.greeting(scope.profile.name, now),
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
          ),
          IconButton(
            key: const Key('settings'),
            tooltip: s.t('Settings', 'الإعدادات'),
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const SettingsScreen())),
          ),
        ],
      ),
      Text('$date · ${hijriDate(now, lang)}', style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withValues(alpha: .7))),
      const SizedBox(height: 14),
    ];
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          ...header,
          PrayerClock(
            builder: (context, settings, now) {
              final (next, at) = nextPrayer(settings, now);
              return InkWell(
                onTap: () => onOpenTab(2),
                borderRadius: BorderRadius.circular(18),
                child: _PrayerHero(
                  label: '${next.label(lang)} ${hhmm(at)}',
                  countdown: countdown(at.difference(now), lang),
                  caption: s.t('Next prayer', 'الصلاة القادمة'),
                ),
              );
            },
          ),
          const SizedBox(height: 12),
          _TopTasks(onOpen: () => onOpenTab(1)),
          const SizedBox(height: 12),
          PrayerClock(builder: (context, settings, now) => AzkarCard(now: now, today: prayerDay(settings, now))),
          const SizedBox(height: 12),
          _MoneyToday(onOpen: () => onOpenTab(4)),
          const SizedBox(height: 12),
          _PrayersToday(onOpen: () => onOpenTab(2)),
        ],
      ),
    );
  }
}

class _PrayerHero extends StatelessWidget {
  const _PrayerHero({required this.label, required this.countdown, required this.caption});
  final String label, countdown, caption;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: scheme.primary, borderRadius: BorderRadius.circular(18)),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(caption, style: TextStyle(color: scheme.onPrimary.withValues(alpha: .85), fontSize: 13)),
                Text(label, style: TextStyle(color: scheme.onPrimary, fontSize: 22, fontWeight: FontWeight.w700)),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(color: scheme.secondary, borderRadius: BorderRadius.circular(99)),
            child: Text(countdown, style: const TextStyle(color: YomiColors.inkLight, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }
}

class _TopTasks extends StatelessWidget {
  const _TopTasks({required this.onOpen});
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final s = scope.s;
    final repo = TasksRepo(scope.db);
    return StreamBuilder(
      stream: repo.watchOpen(),
      builder: (context, snap) {
        final tasks = snap.data ?? const <Task>[];
        final now = DateTime.now();
        final shown = tasks.where((t) => t.top || (t.due != null && !t.due!.isAfter(DateTime(now.year, now.month, now.day, 23, 59)))).take(5).toList();
        final list = shown.isEmpty ? tasks.take(3).toList() : shown;
        return SectionCard(
          color: YomiColors.goals,
          title: s.t('Top 3 and due today', 'أهم 3 والمطلوب النهارده'),
          trailing: TextButton(onPressed: onOpen, child: Text(s.t('All', 'الكل'))),
          child: list.isEmpty
              ? Text(s.t('Nothing planned. Tap the mic or add a task in Plan.', 'مفيش حاجة متخططة. اضغط المايك أو ضيف مهمة من الخطة.'))
              : Column(children: [for (final t in list) TaskTile(task: t, repo: repo)]),
        );
      },
    );
  }
}

class _MoneyToday extends StatelessWidget {
  const _MoneyToday({required this.onOpen});
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final s = scope.s;
    final repo = MoneyRepo(scope.db);
    final now = DateTime.now();
    return FutureBuilder(
      future: repo.monthlyBudget(),
      builder: (context, b) => StreamBuilder(
        stream: repo.watchRange(BudgetMath.monthStart(now), DateTime(now.year, now.month + 1, 1)),
        builder: (context, snap) {
          final txns = snap.data ?? const <Txn>[];
          final budget = b.data ?? 0;
          final spentToday = MoneyRepo.spentOnDay(txns, now);
          final allowance = MoneyRepo.todayAllowance(txns, budget, now);
          final inbox = txns.where((t) => t.status == 'inbox').length;
          return SectionCard(
            color: YomiColors.money,
            title: s.t('Spent today', 'مصروف اليوم'),
            trailing: inbox > 0 ? Text(s.t('$inbox to review', '$inbox للمراجعة')) : null,
            onTap: onOpen,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text.rich(TextSpan(children: [
                  TextSpan(text: formatMinor(spentToday), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                  TextSpan(text: budget > 0 ? '  ${s.t('of', 'من')} ${formatMinor(allowance)} AED' : '  AED'),
                ])),
                if (budget > 0) ...[
                  const SizedBox(height: 6),
                  LinearProgressIndicator(
                    value: allowance == 0 ? 1 : (spentToday / allowance).clamp(0.0, 1.0),
                    minHeight: 7,
                    borderRadius: BorderRadius.circular(9),
                    color: spentToday > allowance ? YomiColors.alert : null,
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _PrayersToday extends StatelessWidget {
  const _PrayersToday({required this.onOpen});
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final s = scope.s;
    final now = DateTime.now();
    final day = DateTime(now.year, now.month, now.day);
    return StreamBuilder(
      stream: PrayerLogRepo(scope.db).watchRange(day, day),
      builder: (context, snap) {
        final n = prayedCount(snap.data ?? const {}, now);
        return SectionCard(
          color: YomiColors.deen,
          title: s.t('Prayers today', 'صلوات اليوم'),
          trailing: Text('$n/5', style: const TextStyle(fontWeight: FontWeight.w700)),
          onTap: onOpen,
          child: LinearProgressIndicator(value: n / 5, minHeight: 7, borderRadius: BorderRadius.circular(9)),
        );
      },
    );
  }
}
