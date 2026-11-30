import 'package:material_ui/material_ui.dart';

import 'core/theme/yomi_theme.dart';
import 'features/money/sms/parser_lab_screen.dart';

void main() {
  runApp(const YomiApp());
}

class YomiApp extends StatelessWidget {
  const YomiApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Yomi',
      debugShowCheckedModeBanner: false,
      theme: yomiTheme(Brightness.light),
      darkTheme: yomiTheme(Brightness.dark),
      themeMode: ThemeMode.system,
      home: const HomeScreen(),
    );
  }
}

/// Phase 0 home. Replaced by the real Today screen in Phase 1.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              'Yomi',
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            Text('يومي · Phase 0 preview', style: TextStyle(color: scheme.onSurface.withValues(alpha: .7))),
            const SizedBox(height: 20),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Bank SMS reader', style: TextStyle(fontWeight: FontWeight.w700, color: scheme.primary)),
                    const SizedBox(height: 6),
                    const Text('Paste an ADCB message and check that Yomi reads the amount, merchant, card and time correctly.'),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(builder: (_) => const ParserLabScreen()),
                      ),
                      child: const Text('Open SMS parser lab'),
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
