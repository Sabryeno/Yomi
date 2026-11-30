import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import '../../app/app_scope.dart';
import '../../core/notify/notifications.dart';
import '../../core/theme/yomi_theme.dart';
import '../deen/azkar.dart';
import '../deen/deen_screen.dart' show hhmm;
import '../deen/prayer_service.dart';
import '../money/money_repo.dart';
import '../plan/plan_screen.dart';
import '../settings/settings_screen.dart';
import 'ai_services.dart';
import 'when_resolver.dart';

Future<void> showVoiceSheet(BuildContext context) =>
    Navigator.of(context).push(MaterialPageRoute<void>(fullscreenDialog: true, builder: (_) => const VoiceCaptureScreen()));

enum _Stage { idle, recording, transcribing, thinking, review, error }

class VoiceCaptureScreen extends StatefulWidget {
  const VoiceCaptureScreen({super.key});

  @override
  State<VoiceCaptureScreen> createState() => _VoiceCaptureScreenState();
}

class _VoiceCaptureScreenState extends State<VoiceCaptureScreen> {
  final _recorder = AudioRecorder();
  final _typed = TextEditingController();
  _Stage _stage = _Stage.idle;
  String? _error;
  String _transcript = '';
  List<_Card> _cards = [];
  bool? _hasKeys;
  Timer? _ticker;
  int _seconds = 0;

  @override
  void initState() {
    super.initState();
    _checkKeys();
  }

  Future<void> _checkKeys() async {
    final a = await AiKeys.anthropic();
    final o = await AiKeys.openai();
    if (mounted) setState(() => _hasKeys = a != null && o != null);
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _recorder.dispose();
    _typed.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    if (!await _recorder.hasPermission()) {
      setState(() {
        _stage = _Stage.error;
        _error = AppScope.of(context).s.t('Microphone permission is needed.', 'محتاجين إذن المايك.');
      });
      return;
    }
    final dir = Directory(p.join((await getApplicationSupportDirectory()).path, 'voice'));
    await dir.create(recursive: true);
    final path = p.join(dir.path, '${DateTime.now().millisecondsSinceEpoch}.m4a');
    await _recorder.start(const RecordConfig(encoder: AudioEncoder.aacLc, sampleRate: 16000, numChannels: 1), path: path);
    _seconds = 0;
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => setState(() => _seconds++));
    setState(() => _stage = _Stage.recording);
  }

  Future<void> _stop() async {
    _ticker?.cancel();
    final path = await _recorder.stop();
    if (path == null) return;
    final key = await AiKeys.openai();
    if (key == null) return;
    setState(() => _stage = _Stage.transcribing);
    try {
      final text = await OpenAiTranscriber(key).transcribe(File(path));
      await _understand(text);
    } on Object catch (e) {
      setState(() {
        _stage = _Stage.error;
        _error = '$e';
      });
    }
  }

  Future<void> _understand(String text) async {
    final scope = AppScope.of(context);
    final key = await AiKeys.anthropic();
    if (key == null || text.trim().isEmpty) {
      setState(() => _stage = _Stage.idle);
      return;
    }
    setState(() {
      _transcript = text;
      _stage = _Stage.thinking;
    });
    try {
      final cats = await MoneyRepo(scope.db).watchCategories().first;
      final items = await ClaudeParser(key).parse(
        transcript: text,
        now: DateTime.now(),
        timezone: Notifier.instance.timezoneName,
        people: [for (final x in scope.profile.people) (name: x.name, relation: x.relation.name)],
        categoryKeys: [for (final c in cats) if (c.key != null) c.key!],
      );
      final settings = await PrayerSettings.load(scope.db);
      final now = DateTime.now();
      setState(() {
        _cards = [for (final i in items) _Card(i, resolveWhen(i.when, now, (d) => prayerDay(settings, d)))];
        _stage = _Stage.review;
      });
    } on Object catch (e) {
      setState(() {
        _stage = _Stage.error;
        _error = '$e';
      });
    }
  }

  Future<void> _saveAll() async {
    final scope = AppScope.of(context);
    final money = MoneyRepo(scope.db);
    final tasks = TasksRepo(scope.db);
    final cats = await money.watchCategories().first;
    for (final c in _cards.where((c) => c.keep)) {
      final i = c.item;
      final person = scope.profile.people.where((x) => x.name == i.person).firstOrNull;
      switch (i.kind) {
        case 'expense' || 'income':
          if (i.amount == null) continue;
          await money.addManual(
            amountMinor: (i.amount! * 100).round(),
            type: i.kind == 'expense' ? 'purchase' : 'deposit',
            currency: i.currency ?? 'AED',
            merchant: i.title,
            categoryId: cats.where((x) => x.key == i.category).firstOrNull?.id,
            at: c.when,
            source: 'voice',
            note: _transcript,
          );
        case 'prayer_log':
          final prayer = Prayer.values.where((x) => x.name == i.title.toLowerCase()).firstOrNull;
          if (prayer != null) await PrayerLogRepo(scope.db).set(c.when ?? DateTime.now(), prayer, 'onTime');
        default:
          final prefix = switch (i.kind) {
            'wishlist' => scope.s.t('Wishlist: ', 'أمنية: '),
            'note' => scope.s.t('Note: ', 'ملاحظة: '),
            _ => '',
          };
          final id = await tasks.add(
            '$prefix${i.title}',
            space: i.kind == 'work_task' ? 'work' : 'personal',
            due: c.when,
            personId: person?.id,
            source: 'voice',
          );
          if (c.when != null && (i.kind == 'reminder' || i.kind == 'task' || i.kind == 'work_task')) {
            await Notifier.instance.scheduleTask(id, i.title, c.when!, scope.lang);
          }
      }
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(s.voice)),
      body: SafeArea(
        child: _hasKeys == false
            ? _NeedKeys(onDone: _checkKeys)
            : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (_stage == _Stage.idle || _stage == _Stage.recording || _stage == _Stage.error) ...[
                    const SizedBox(height: 16),
                    Text(
                      _stage == _Stage.recording
                          ? '${s.t('Listening', 'بسمعك')} · ${_seconds}s'
                          : s.t('Tap and speak. Arabic, English or both.', 'اضغط واتكلم. عربي أو إنجليزي أو الاتنين.'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 16),
                    ),
                    const SizedBox(height: 24),
                    Center(
                      child: GestureDetector(
                        onTap: _stage == _Stage.recording ? _stop : _start,
                        child: Container(
                          width: 120,
                          height: 120,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: _stage == _Stage.recording ? YomiColors.alert : scheme.secondary,
                          ),
                          child: Icon(_stage == _Stage.recording ? Icons.stop : Icons.mic, size: 52, color: YomiColors.inkLight),
                        ),
                      ),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 16),
                      Text(_error!, textAlign: TextAlign.center, style: TextStyle(color: scheme.error)),
                    ],
                    const SizedBox(height: 32),
                    TextField(
                      controller: _typed,
                      minLines: 1,
                      maxLines: 4,
                      decoration: InputDecoration(
                        hintText: s.t('…or type it', '…أو اكتبها'),
                        suffixIcon: IconButton(icon: const Icon(Icons.send), onPressed: () => _understand(_typed.text)),
                      ),
                    ),
                  ],
                  if (_stage == _Stage.transcribing || _stage == _Stage.thinking) ...[
                    const SizedBox(height: 48),
                    const Center(child: CircularProgressIndicator()),
                    const SizedBox(height: 16),
                    Text(
                      _stage == _Stage.transcribing ? s.t('Writing down what you said…', 'بكتب اللي قلته…') : s.t('Sorting it out…', 'بنظّمه…'),
                      textAlign: TextAlign.center,
                    ),
                  ],
                  if (_stage == _Stage.review) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: scheme.onSurface.withValues(alpha: .06), borderRadius: BorderRadius.circular(12)),
                      child: Text(_transcript),
                    ),
                    const SizedBox(height: 12),
                    if (_cards.isEmpty) Text(s.t('Nothing to save was found.', 'ملقيتش حاجة أحفظها.')),
                    for (final c in _cards) _ItemCard(card: c, onChanged: () => setState(() {})),
                    const SizedBox(height: 12),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: scheme.secondary,
                        foregroundColor: YomiColors.inkLight,
                        minimumSize: const Size.fromHeight(52),
                      ),
                      onPressed: _cards.any((c) => c.keep) ? _saveAll : null,
                      child: Text(s.t('Save ${_cards.where((c) => c.keep).length}', 'حفظ ${_cards.where((c) => c.keep).length}'),
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                    ),
                    TextButton(
                      onPressed: () => setState(() {
                        _stage = _Stage.idle;
                        _cards = [];
                      }),
                      child: Text(s.t('Record again', 'سجّل تاني')),
                    ),
                  ],
                ],
              ),
      ),
    );
  }
}

class _Card {
  _Card(this.item, this.when);
  final CapturedItem item;
  DateTime? when;
  bool keep = true;
}

class _ItemCard extends StatelessWidget {
  const _ItemCard({required this.card, required this.onChanged});
  final _Card card;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final i = card.item;
    final (label, color) = switch (i.kind) {
      'expense' => (s.t('Expense', 'مصروف'), YomiColors.money),
      'income' => (s.t('Income', 'دخل'), YomiColors.money),
      'reminder' => (s.t('Reminder', 'تذكير'), YomiColors.family),
      'wishlist' => (s.t('Wishlist', 'أمنية'), YomiColors.family),
      'work_task' => (s.t('Work task', 'مهمة شغل'), YomiColors.plan),
      'prayer_log' => (s.t('Prayer', 'صلاة'), YomiColors.deen),
      'note' => (s.t('Note', 'ملاحظة'), YomiColors.goals),
      _ => (s.t('Task', 'مهمة'), YomiColors.goals),
    };
    final details = [
      if (i.amount != null) '${i.amount!.toStringAsFixed(2)} ${i.currency ?? 'AED'}',
      if (i.category != null) i.category!,
      if (i.person != null) i.person!,
      if (card.when != null) '${card.when!.day}/${card.when!.month} ${hhmm(card.when!)}',
    ].join(' · ');
    return Opacity(
      opacity: card.keep ? 1 : .45,
      child: Card(
        margin: const EdgeInsets.only(bottom: 10),
        clipBehavior: Clip.antiAlias,
        child: Container(
          decoration: BoxDecoration(border: Border(top: BorderSide(color: color, width: 3))),
          padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 13)),
                    const SizedBox(height: 2),
                    Text(i.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                    if (details.isNotEmpty) Text(details, style: const TextStyle(fontSize: 13)),
                    if (i.confidence < .6) Text(s.t('Not sure, please check', 'مش متأكد، راجعها'), style: const TextStyle(fontSize: 12)),
                  ],
                ),
              ),
              IconButton(
                tooltip: card.keep ? s.t('Remove', 'شيل') : s.t('Keep', 'خليها'),
                icon: Icon(card.keep ? Icons.close : Icons.undo),
                onPressed: () {
                  card.keep = !card.keep;
                  onChanged();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NeedKeys extends StatelessWidget {
  const _NeedKeys({required this.onDone});
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(s.t('Voice needs two keys', 'التسجيل الصوتي محتاج مفتاحين'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Text(s.t(
            'An OpenAI key turns your voice into text, and an Anthropic (Claude) key sorts it into tasks, expenses and reminders. '
                'Only the audio and text of each note are sent, never your data.',
            'مفتاح OpenAI بيحوّل صوتك لكلام مكتوب، ومفتاح Anthropic (Claude) بيرتبه لمهام ومصاريف وتذكيرات. '
                'بنبعت صوت ونص الملاحظة بس، عمرنا ما بنبعت بياناتك.',
          )),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () async {
              await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const AiKeysScreen()));
              onDone();
            },
            child: Text(s.t('Add keys', 'إضافة المفاتيح')),
          ),
        ],
      ),
    );
  }
}
