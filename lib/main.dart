import 'package:material_ui/material_ui.dart';

import 'core/i18n/strings.dart';
import 'core/profile/profile.dart';
import 'core/theme/yomi_theme.dart';
import 'features/money/sms/parser_lab_screen.dart';
import 'features/onboarding/onboarding_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const YomiApp());
}

class YomiApp extends StatefulWidget {
  const YomiApp({super.key});

  @override
  State<YomiApp> createState() => _YomiAppState();
}

class _YomiAppState extends State<YomiApp> {
  Profile? _profile;
  bool _loading = true;
  String _lang = 'en';

  @override
  void initState() {
    super.initState();
    ProfileStore.load().then((p) {
      if (!mounted) return;
      setState(() {
        _profile = p;
        _lang = p?.lang ?? 'en';
        _loading = false;
      });
    });
  }

  Future<void> _save(Profile p) async {
    await ProfileStore.save(p);
    if (!mounted) return;
    setState(() {
      _profile = p;
      _lang = p.lang;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Yomi',
      debugShowCheckedModeBanner: false,
      theme: yomiTheme(Brightness.light),
      darkTheme: yomiTheme(Brightness.dark),
      themeMode: ThemeMode.system,
      locale: Locale(_lang),
      supportedLocales: const [Locale('en'), Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: _loading
          ? const Scaffold(body: SizedBox.shrink())
          : _profile == null
              ? OnboardingScreen(
                  onDone: _save,
                  onLangChanged: (l) => setState(() => _lang = l),
                )
              : HomeScreen(
                  profile: _profile!,
                  onEdit: (ctx) => Navigator.of(ctx).push(
                    MaterialPageRoute<void>(
                      builder: (routeCtx) => OnboardingScreen(
                        initial: _profile,
                        onDone: (p) async {
                          await _save(p);
                          if (routeCtx.mounted) Navigator.of(routeCtx).pop();
                        },
                        onLangChanged: (l) => setState(() => _lang = l),
                      ),
                    ),
                  ),
                ),
    );
  }
}

/// Phase 0 home. Replaced by the real Today screen in Phase 1.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.profile, required this.onEdit});

  final Profile profile;
  final void Function(BuildContext) onEdit;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final s = S(profile.lang);
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    s.greeting(profile.name, DateTime.now()),
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                IconButton(
                  tooltip: s.editSetup,
                  icon: const Icon(Icons.settings_outlined),
                  onPressed: () => onEdit(context),
                ),
              ],
            ),
            Text('Yomi · ${s.phase0}', style: TextStyle(color: scheme.onSurface.withValues(alpha: .7))),
            const SizedBox(height: 20),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.yourPeople, style: TextStyle(fontWeight: FontWeight.w700, color: scheme.primary)),
                    const SizedBox(height: 8),
                    if (profile.people.isEmpty) Text(s.noPeople),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final p in profile.people)
                          Chip(label: Text('${p.name} · ${p.relation.label(profile.lang)}')),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.smsReader, style: TextStyle(fontWeight: FontWeight.w700, color: scheme.primary)),
                    const SizedBox(height: 6),
                    Text(s.smsReaderSub),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(builder: (_) => ParserLabScreen(profile: profile)),
                      ),
                      child: Text(s.openLab),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
