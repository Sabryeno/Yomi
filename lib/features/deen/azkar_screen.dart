import 'package:flutter/services.dart' show HapticFeedback;
import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import 'azkar.dart';

/// Morning / evening azkar with a tap counter per zikr.
class AzkarScreen extends StatefulWidget {
  const AzkarScreen({super.key, required this.chapter, required this.set, required this.day});
  final AzkarChapter chapter;
  final String set;
  final DateTime day;

  @override
  State<AzkarScreen> createState() => _AzkarScreenState();
}

class _AzkarScreenState extends State<AzkarScreen> {
  bool _showTranslation = false;

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final s = scope.s;
    final repo = AzkarRepo(scope.db);
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.set == 'morning' ? s.t('Morning azkar', 'أذكار الصباح') : s.t('Evening azkar', 'أذكار المساء')),
        actions: [
          IconButton(
            tooltip: s.t('Translation', 'الترجمة'),
            icon: Icon(_showTranslation ? Icons.translate : Icons.g_translate_outlined),
            onPressed: () => setState(() => _showTranslation = !_showTranslation),
          ),
          IconButton(
            tooltip: s.t('Start over', 'ابدأ من جديد'),
            icon: const Icon(Icons.restart_alt),
            onPressed: () => repo.reset(widget.day, widget.set),
          ),
        ],
      ),
      body: StreamBuilder(
        stream: repo.watch(widget.day, widget.set),
        builder: (context, snap) {
          final progress = snap.data ?? const <String, int>{};
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              for (final z in widget.chapter.items)
                _ZikrCard(
                  zikr: z,
                  count: progress[z.id] ?? 0,
                  showTranslation: _showTranslation,
                  onTap: () {
                    final c = progress[z.id] ?? 0;
                    if (c >= z.repeat) return;
                    HapticFeedback.lightImpact();
                    repo.setCount(widget.day, widget.set, z.id, c + 1);
                  },
                ),
              const SizedBox(height: 12),
              Text(
                '${s.t('Source', 'المصدر')}: ${widget.chapter.sourceBook}\n${widget.chapter.sourceUrl}',
                style: TextStyle(fontSize: 12, color: scheme.onSurface.withValues(alpha: .6)),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ZikrCard extends StatelessWidget {
  const _ZikrCard({required this.zikr, required this.count, required this.showTranslation, required this.onTap});
  final Zikr zikr;
  final int count;
  final bool showTranslation;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final done = count >= zikr.repeat;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Opacity(
          opacity: done ? .55 : 1,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  zikr.ar,
                  textDirection: TextDirection.rtl,
                  style: const TextStyle(fontSize: 19, height: 1.9),
                ),
                if (showTranslation && zikr.en.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(zikr.en, textDirection: TextDirection.ltr, style: const TextStyle(fontSize: 14, height: 1.5)),
                ],
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: done ? scheme.primary : scheme.secondary,
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        done ? '✓ ${zikr.repeat}' : '$count / ${zikr.repeat}',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: done ? scheme.onPrimary : const Color(0xFF1D2416),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
