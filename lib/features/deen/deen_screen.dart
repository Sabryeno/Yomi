import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/shell.dart';
import '../../core/theme/yomi_theme.dart';
import 'azkar.dart';
import 'azkar_screen.dart';
import 'prayer_service.dart';

String hhmm(DateTime t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

String countdown(Duration d, String lang) {
  final h = d.inHours, m = d.inMinutes % 60;
  if (lang == 'ar') return h > 0 ? 'بعد $hس $mد' : 'بعد $mد';
  return h > 0 ? 'in ${h}h ${m}m' : 'in ${m}m';
}

String statusLabel(String status, String lang) {
  const en = {'onTime': 'On time', 'congregation': 'In congregation', 'late': 'Late', 'missed': 'Missed'};
  const ar = {'onTime': 'في وقتها', 'congregation': 'جماعة', 'late': 'متأخرة', 'missed': 'فاتت'};
  return (lang == 'ar' ? ar : en)[status] ?? status;
}

/// Loads prayer settings and rebuilds every minute so countdowns stay fresh.
class PrayerClock extends StatefulWidget {
  const PrayerClock({super.key, required this.builder});
  final Widget Function(BuildContext, PrayerSettings, DateTime now) builder;

  @override
  State<PrayerClock> createState() => _PrayerClockState();
}

class _PrayerClockState extends State<PrayerClock> {
  PrayerSettings? _settings;
  Timer? _timer;
  StreamSubscription<String?>? _sub;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final db = AppScope.of(context).db;
    _sub ??= db.watchSetting('prayer.city').listen((_) async {
      final s = await PrayerSettings.load(db);
      if (mounted) setState(() => _settings = s);
    });
    _timer ??= Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = _settings;
    if (s == null) return const SizedBox(height: 80);
    return widget.builder(context, s, DateTime.now());
  }
}

class DeenScreen extends StatelessWidget {
  const DeenScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final s = scope.s;
    final lang = scope.lang;
    return SafeArea(
      child: PrayerClock(
        builder: (context, settings, now) {
          final today = prayerDay(settings, now);
          final (next, at) = nextPrayer(settings, now);
          final logs = PrayerLogRepo(scope.db);
          final weekStart = DateTime(now.year, now.month, now.day).subtract(Duration(days: now.weekday - 1));
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(s.tabDeen, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
                  ),
                  IconButton(
                    tooltip: s.t('Prayer settings', 'إعدادات الصلاة'),
                    icon: const Icon(Icons.tune),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(builder: (_) => PrayerSettingsScreen(initial: settings)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              _NextPrayerHero(
                hijri: hijriDate(now, lang),
                city: settings.city.name(lang),
                label: '${next.label(lang)} ${hhmm(at)}',
                countdown: countdown(at.difference(now), lang),
              ),
              const SizedBox(height: 12),
              StreamBuilder(
                stream: logs.watchRange(weekStart, weekStart.add(const Duration(days: 6))),
                builder: (context, snap) {
                  final map = snap.data ?? const {};
                  return Column(
                    children: [
                      SectionCard(
                        color: YomiColors.deen,
                        title: s.t('Today', 'اليوم'),
                        trailing: Text('${prayedCount(map, now)}/5'),
                        child: Column(
                          children: [
                            for (final p in Prayer.values)
                              _PrayerRow(
                                prayer: p,
                                time: today.of(p),
                                status: map[(dayKey(now), p.index)],
                                isNext: p == next && at.day == now.day,
                                onPick: (st) => logs.set(now, p, st),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      SectionCard(
                        color: YomiColors.deen,
                        title: s.t('This week', 'هذا الأسبوع'),
                        child: _WeekGrid(weekStart: weekStart, logs: map, lang: lang),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 12),
              AzkarCard(now: now, today: today),
            ],
          );
        },
      ),
    );
  }
}

class _NextPrayerHero extends StatelessWidget {
  const _NextPrayerHero({required this.hijri, required this.city, required this.label, required this.countdown});
  final String hijri, city, label, countdown;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: Container(
        color: scheme.primary,
        child: Stack(
          children: [
            Positioned.fill(child: CustomPaint(painter: _StarPattern(scheme.onPrimary.withValues(alpha: .13)))),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('$hijri · $city', style: TextStyle(color: scheme.onPrimary.withValues(alpha: .85), fontSize: 13)),
                  const SizedBox(height: 4),
                  Text(label, style: TextStyle(color: scheme.onPrimary, fontSize: 26, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(color: scheme.secondary, borderRadius: BorderRadius.circular(99)),
                    child: Text(countdown, style: const TextStyle(color: YomiColors.inkLight, fontWeight: FontWeight.w700)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Subtle eight-pointed star pattern, used only in the Deen section.
class _StarPattern extends CustomPainter {
  _StarPattern(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    const step = 34.0;
    for (var y = 0.0, row = 0; y < size.height + step; y += step * .8, row++) {
      for (var x = (row.isOdd ? step / 2 : 0.0); x < size.width + step; x += step) {
        final c = Offset(x, y);
        canvas.drawRect(Rect.fromCenter(center: c, width: 14, height: 14), paint);
        canvas.save();
        canvas.translate(c.dx, c.dy);
        canvas.rotate(0.7853981634);
        canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: 14, height: 14), paint);
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(_StarPattern old) => old.color != color;
}

class _PrayerRow extends StatelessWidget {
  const _PrayerRow({required this.prayer, required this.time, required this.status, required this.isNext, required this.onPick});
  final Prayer prayer;
  final DateTime time;
  final String? status;
  final bool isNext;
  final ValueChanged<String?> onPick;

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final lang = scope.lang;
    final scheme = Theme.of(context).colorScheme;
    final done = status != null && status != 'missed';
    return InkWell(
      onTap: () async {
        final picked = await showModalBottomSheet<String>(
          context: context,
          builder: (_) => SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(title: Text(prayer.label(lang), style: const TextStyle(fontWeight: FontWeight.w700))),
                for (final st in PrayerLogRepo.statuses)
                  ListTile(
                    leading: Icon(st == 'missed' ? Icons.close : Icons.check_circle_outline),
                    title: Text(statusLabel(st, lang)),
                    selected: st == status,
                    onTap: () => Navigator.pop(context, st),
                  ),
                if (status != null)
                  ListTile(
                    leading: const Icon(Icons.undo),
                    title: Text(scope.s.t('Clear', 'مسح')),
                    onTap: () => Navigator.pop(context, ''),
                  ),
              ],
            ),
          ),
        );
        if (picked != null) onPick(picked.isEmpty ? null : picked);
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(
          children: [
            Icon(
              done ? Icons.check_circle : (status == 'missed' ? Icons.cancel_outlined : Icons.radio_button_unchecked),
              color: done ? scheme.primary : (status == 'missed' ? YomiColors.alert : scheme.onSurface.withValues(alpha: .5)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(prayer.label(lang), style: TextStyle(fontWeight: isNext ? FontWeight.w700 : FontWeight.w400, fontSize: 16)),
            ),
            if (status != null)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 10),
                child: Text(statusLabel(status!, lang), style: TextStyle(color: scheme.primary, fontSize: 13)),
              ),
            if (isNext)
              Container(
                margin: const EdgeInsetsDirectional.only(end: 10),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(color: scheme.secondary, borderRadius: BorderRadius.circular(6)),
                child: Text(scope.s.t('Next', 'القادمة'), style: const TextStyle(color: YomiColors.inkLight, fontSize: 12, fontWeight: FontWeight.w700)),
              ),
            Text(hhmm(time), style: const TextStyle(fontFeatures: [FontFeature.tabularFigures()], fontSize: 16)),
          ],
        ),
      ),
    );
  }
}

class _WeekGrid extends StatelessWidget {
  const _WeekGrid({required this.weekStart, required this.logs, required this.lang});
  final DateTime weekStart;
  final Map<(String, int), String> logs;
  final String lang;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    const en = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    const ar = ['ن', 'ث', 'ر', 'خ', 'ج', 'س', 'ح'];
    var total = 0;
    final cols = <Widget>[];
    for (var d = 0; d < 7; d++) {
      final day = weekStart.add(Duration(days: d));
      total += prayedCount(logs, day);
      cols.add(
        Expanded(
          child: Column(
            children: [
              Text((lang == 'ar' ? ar : en)[d], style: const TextStyle(fontSize: 12)),
              const SizedBox(height: 4),
              for (final p in Prayer.values)
                Container(
                  height: 10,
                  margin: const EdgeInsets.symmetric(horizontal: 3, vertical: 2),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(3),
                    color: switch (logs[(dayKey(day), p.index)]) {
                      null => scheme.onSurface.withValues(alpha: .08),
                      'missed' => YomiColors.alert.withValues(alpha: .5),
                      'late' => scheme.primary.withValues(alpha: .45),
                      _ => scheme.primary,
                    },
                  ),
                ),
            ],
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: cols),
        const SizedBox(height: 8),
        Text(AppScope.of(context).s.t('$total of 35 prayed', '$total من 35 صلاة'), style: const TextStyle(fontSize: 13)),
      ],
    );
  }
}

class AzkarCard extends StatelessWidget {
  const AzkarCard({super.key, required this.now, required this.today});
  final DateTime now;
  final PrayerDay today;

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final s = scope.s;
    final set = currentAzkarSet(now, today);
    return FutureBuilder(
      future: AzkarChapter.load(),
      builder: (context, chap) {
        final chapter = chap.data;
        return StreamBuilder(
          stream: AzkarRepo(scope.db).watch(now, set),
          builder: (context, snap) {
            final done = chapter == null ? 0 : completedCount(chapter, snap.data ?? const {});
            final total = chapter?.items.length ?? 0;
            return SectionCard(
              color: YomiColors.deen,
              title: set == 'morning' ? s.t('Morning azkar', 'أذكار الصباح') : s.t('Evening azkar', 'أذكار المساء'),
              trailing: Text('$done / $total'),
              onTap: chapter == null
                  ? null
                  : () => Navigator.of(context).push(
                        MaterialPageRoute<void>(builder: (_) => AzkarScreen(chapter: chapter, set: set, day: now)),
                      ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  LinearProgressIndicator(value: total == 0 ? 0 : done / total, minHeight: 7, borderRadius: BorderRadius.circular(9)),
                  const SizedBox(height: 8),
                  Text(s.t('Tap to open and count', 'اضغط للفتح والعدّ'), style: const TextStyle(fontSize: 13)),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class PrayerSettingsScreen extends StatefulWidget {
  const PrayerSettingsScreen({super.key, required this.initial});
  final PrayerSettings initial;

  @override
  State<PrayerSettingsScreen> createState() => _PrayerSettingsScreenState();
}

class _PrayerSettingsScreenState extends State<PrayerSettingsScreen> {
  late City _city = widget.initial.city;
  late final List<int> _offsets = [...widget.initial.offsets];

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final s = scope.s;
    final lang = scope.lang;
    final preview = prayerDay(PrayerSettings(city: _city, offsets: _offsets), DateTime.now());
    return Scaffold(
      appBar: AppBar(title: Text(s.t('Prayer settings', 'إعدادات الصلاة'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          DropdownButtonFormField<String>(
            initialValue: _city.key,
            decoration: InputDecoration(labelText: s.t('City', 'المدينة')),
            items: [for (final c in cities) DropdownMenuItem(value: c.key, child: Text(c.name(lang)))],
            onChanged: (k) => setState(() => _city = cityByKey(k)),
          ),
          const SizedBox(height: 8),
          Text(
            s.t(
              'Method: ${_city.method.name}. Adjust any prayer by minutes to match your mosque.',
              'طريقة الحساب: ${_city.method.name}. عدّل أي صلاة بالدقائق لتطابق مسجدك.',
            ),
            style: const TextStyle(fontSize: 13),
          ),
          const SizedBox(height: 12),
          for (final p in Prayer.values)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(p.label(lang)),
              subtitle: Text(hhmm(preview.of(p))),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(icon: const Icon(Icons.remove), onPressed: () => setState(() => _offsets[p.index]--)),
                  SizedBox(width: 44, child: Text('${_offsets[p.index] > 0 ? '+' : ''}${_offsets[p.index]}', textAlign: TextAlign.center)),
                  IconButton(icon: const Icon(Icons.add), onPressed: () => setState(() => _offsets[p.index]++)),
                ],
              ),
            ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () async {
              await PrayerSettings(city: _city, offsets: _offsets).save(scope.db);
              if (context.mounted) Navigator.pop(context);
            },
            child: Text(s.t('Save', 'حفظ')),
          ),
        ],
      ),
    );
  }
}
