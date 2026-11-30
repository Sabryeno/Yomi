import 'package:material_ui/material_ui.dart';

import '../core/theme/yomi_theme.dart';
import '../features/deen/deen_screen.dart';
import '../features/family/family_screen.dart';
import '../features/money/money_screen.dart';
import '../features/plan/plan_screen.dart';
import '../features/today/today_screen.dart';
import '../features/voice/voice_sheet.dart';
import 'app_scope.dart';

/// Bottom navigation with five tabs and the gold mic button on every tab.
class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _tab = 0;

  void goTo(int tab) => setState(() => _tab = tab);

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final pages = [
      TodayScreen(onOpenTab: goTo),
      const PlanScreen(),
      const DeenScreen(),
      const FamilyScreen(),
      const MoneyScreen(),
    ];
    return Scaffold(
      body: IndexedStack(index: _tab, children: pages),
      floatingActionButton: FloatingActionButton(
        key: const Key('mic'),
        tooltip: s.voice,
        backgroundColor: Theme.of(context).colorScheme.secondary,
        foregroundColor: YomiColors.inkLight,
        shape: const CircleBorder(),
        onPressed: () => showVoiceSheet(context),
        child: const Icon(Icons.mic, size: 28),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: goTo,
        destinations: [
          NavigationDestination(icon: const Icon(Icons.wb_sunny_outlined), selectedIcon: const Icon(Icons.wb_sunny), label: s.tabToday),
          NavigationDestination(icon: const Icon(Icons.event_note_outlined), selectedIcon: const Icon(Icons.event_note), label: s.tabPlan),
          NavigationDestination(icon: const Icon(Icons.mosque_outlined), selectedIcon: const Icon(Icons.mosque), label: s.tabDeen),
          NavigationDestination(icon: const Icon(Icons.favorite_outline), selectedIcon: const Icon(Icons.favorite), label: s.tabFamily),
          NavigationDestination(icon: const Icon(Icons.account_balance_wallet_outlined), selectedIcon: const Icon(Icons.account_balance_wallet), label: s.tabMoney),
        ],
      ),
    );
  }
}

/// Card with the thin section-colour line on top (design system rule).
class SectionCard extends StatelessWidget {
  const SectionCard({super.key, required this.color, this.title, this.trailing, required this.child, this.onTap});

  final Color color;
  final String? title;
  final Widget? trailing;
  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(border: Border(top: BorderSide(color: color, width: 3))),
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (title != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(title!, style: TextStyle(fontWeight: FontWeight.w700, color: scheme.primary)),
                      ),
                      ?trailing,
                    ],
                  ),
                ),
              child,
            ],
          ),
        ),
      ),
    );
  }
}
