import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/shell.dart';
import '../../core/profile/profile.dart';
import '../../core/theme/yomi_theme.dart';
import '../onboarding/onboarding_screen.dart';

/// Phase 1: the user's own people. Health, requests, call schedule and
/// Family Circle arrive in Phase 2 / 2.5.
class FamilyScreen extends StatelessWidget {
  const FamilyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final s = scope.s;
    final people = scope.profile.people;
    final household = people.where((p) => p.relation.isHousehold).toList();
    final others = people.where((p) => !p.relation.isHousehold).toList();
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(s.tabFamily, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
              ),
              IconButton(
                tooltip: s.editSetup,
                icon: const Icon(Icons.person_add_alt),
                onPressed: () => openSetup(context),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (people.isEmpty)
            SectionCard(
              color: YomiColors.family,
              title: s.noPeople,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.yourPeopleSub),
                  const SizedBox(height: 10),
                  FilledButton(onPressed: () => openSetup(context), child: Text(s.addPerson)),
                ],
              ),
            ),
          if (household.isNotEmpty) _Group(title: s.t('My household', 'بيتي'), people: household),
          if (others.isNotEmpty) _Group(title: s.t('Parents and siblings', 'الأهل والإخوات'), people: others),
          const SizedBox(height: 8),
          Text(
            s.t('Health notes, requests, call reminders and Family Circle come in the next phase.',
                'الملاحظات الصحية والطلبات وتذكير المكالمات ودائرة العائلة جايين في المرحلة الجاية.'),
            style: const TextStyle(fontSize: 13),
          ),
        ],
      ),
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.title, required this.people});
  final String title;
  final List<Person> people;

  @override
  Widget build(BuildContext context) {
    final lang = AppScope.of(context).lang;
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SectionCard(
        color: YomiColors.family,
        title: title,
        child: Column(
          children: [
            for (final p in people)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                  backgroundColor: YomiColors.family,
                  foregroundColor: Colors.white,
                  child: Text(p.name.characters.first.toUpperCase()),
                ),
                title: Text(p.name),
                subtitle: Text([p.relation.label(lang), if (p.city != null) p.city!].join(' · ')),
                trailing: Icon(Icons.chevron_right, color: scheme.onSurface.withValues(alpha: .4)),
              ),
          ],
        ),
      ),
    );
  }
}

void openSetup(BuildContext context) {
  final scope = AppScope.of(context);
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (routeCtx) => OnboardingScreen(
        initial: scope.profile,
        onLangChanged: (_) {},
        onDone: (p) async {
          await scope.saveProfile(p);
          if (routeCtx.mounted) Navigator.of(routeCtx).pop();
        },
      ),
    ),
  );
}
