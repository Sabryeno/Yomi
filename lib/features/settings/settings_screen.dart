import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../deen/deen_screen.dart';
import '../deen/prayer_service.dart';
import '../family/family_screen.dart';
import '../lock/app_lock.dart';
import '../money/money_screen.dart';
import '../voice/ai_services.dart';
import '../../core/notify/notifications.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _lock = LockService();
  bool? _lockOn;
  bool _bioOn = false;
  bool _bioAvailable = false;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final on = await _lock.enabled;
    final bio = await _lock.biometricOn;
    final avail = await _lock.biometricAvailable();
    if (mounted) {
      setState(() {
        _lockOn = on;
        _bioOn = bio;
        _bioAvailable = avail;
      });
    }
  }

  Future<String?> _askPin(String title) async {
    final ctl = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: ctl,
          autofocus: true,
          obscureText: true,
          maxLength: 6,
          keyboardType: TextInputType.number,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(AppScope.of(context).s.cancel)),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctl.text), child: const Text('OK')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final s = scope.s;
    return Scaffold(
      appBar: AppBar(title: Text(s.t('Settings', 'الإعدادات'))),
      body: ListView(
        children: [
          ListTile(
            leading: const Icon(Icons.person_outline),
            title: Text(s.t('Profile, language and people', 'الملف واللغة والناس')),
            subtitle: Text(scope.profile.name),
            onTap: () => openSetup(context),
          ),
          ListTile(
            leading: const Icon(Icons.mosque_outlined),
            title: Text(s.t('Prayer times', 'مواقيت الصلاة')),
            onTap: () async {
              final ps = await PrayerSettings.load(scope.db);
              if (context.mounted) {
                Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => PrayerSettingsScreen(initial: ps)));
              }
            },
          ),
          ListTile(
            leading: const Icon(Icons.account_balance_wallet_outlined),
            title: Text(s.t('Monthly budget', 'الميزانية الشهرية')),
            onTap: () => editBudget(context),
          ),
          ListTile(
            leading: const Icon(Icons.key_outlined),
            title: Text(s.t('AI keys for voice notes', 'مفاتيح الذكاء الاصطناعي للتسجيل الصوتي')),
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const AiKeysScreen())),
          ),
          ListTile(
            leading: const Icon(Icons.notifications_outlined),
            title: Text(s.t('Notifications', 'الإشعارات')),
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const NotificationSettingsScreen())),
          ),
          const Divider(),
          SwitchListTile(
            secondary: const Icon(Icons.lock_outline),
            title: Text(s.t('App lock (PIN)', 'قفل التطبيق (رقم سري)')),
            subtitle: Text(s.t('Asks for your PIN when Yomi opens', 'يطلب الرقم السري لما يومي يفتح')),
            value: _lockOn ?? false,
            onChanged: _lockOn == null
                ? null
                : (on) async {
                    if (on) {
                      final pin = await _askPin(s.t('Choose a 4 to 6 digit PIN', 'اختار رقم سري من 4 لـ 6 أرقام'));
                      if (pin == null || !RegExp(r'^\d{4,6}$').hasMatch(pin)) return;
                      final again = await _askPin(s.t('Enter it again', 'اكتبه تاني'));
                      if (again != pin) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t('PINs did not match', 'الرقمين مش زي بعض'))));
                        }
                        return;
                      }
                      await _lock.setPin(pin);
                    } else {
                      final pin = await _askPin(s.t('Enter your PIN to turn the lock off', 'اكتب الرقم السري لإلغاء القفل'));
                      if (pin == null || !await _lock.checkPin(pin)) return;
                      await _lock.disable();
                    }
                    await _refresh();
                  },
          ),
          if (_lockOn == true && _bioAvailable)
            SwitchListTile(
              secondary: const Icon(Icons.fingerprint),
              title: Text(s.t('Unlock with fingerprint or face', 'الفتح بالبصمة أو الوجه')),
              value: _bioOn,
              onChanged: (on) async {
                if (on && !await _lock.tryBiometric(s.t('Confirm to turn on', 'أكّد للتفعيل'))) return;
                await _lock.setBiometric(on);
                await _refresh();
              },
            ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.privacy_tip_outlined),
            title: Text(s.t('Privacy', 'الخصوصية')),
            subtitle: Text(s.t(
              'Everything is stored encrypted on this phone. No analytics, ads or trackers.',
              'كل حاجة متخزنة ومتشفرة على الموبايل ده. مفيش إحصائيات ولا إعلانات ولا تتبع.',
            )),
          ),
        ],
      ),
    );
  }
}

class AiKeysScreen extends StatefulWidget {
  const AiKeysScreen({super.key});

  @override
  State<AiKeysScreen> createState() => _AiKeysScreenState();
}

class _AiKeysScreenState extends State<AiKeysScreen> {
  final _anthropic = TextEditingController();
  final _openai = TextEditingController();
  bool _hasA = false, _hasO = false;

  @override
  void initState() {
    super.initState();
    AiKeys.anthropic().then((v) => setState(() => _hasA = v != null));
    AiKeys.openai().then((v) => setState(() => _hasO = v != null));
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    Widget field(TextEditingController c, String label, bool saved) => TextField(
          controller: c,
          obscureText: true,
          decoration: InputDecoration(
            labelText: label,
            helperText: saved ? s.t('Saved. Paste a new one to replace it.', 'محفوظ. الصق مفتاح جديد لو عايز تغيره.') : null,
          ),
        );
    return Scaffold(
      appBar: AppBar(title: Text(s.t('AI keys', 'مفاتيح الذكاء الاصطناعي'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(s.t(
            'Keys are stored only in this phone\'s secure storage (Android Keystore). '
                'Set a monthly spending limit on each account so a key can never cost more than you allow.',
            'المفاتيح بتتخزن في التخزين الآمن للموبايل بس (Android Keystore). '
                'حط حد صرف شهري على كل حساب علشان المفتاح ميكلفش أكتر من اللي تحدده.',
          )),
          const SizedBox(height: 16),
          field(_anthropic, 'Anthropic (Claude) API key', _hasA),
          const SizedBox(height: 4),
          Text(s.t('From console.anthropic.com → API keys', 'من console.anthropic.com ← API keys'), style: const TextStyle(fontSize: 12)),
          const SizedBox(height: 16),
          field(_openai, 'OpenAI API key', _hasO),
          const SizedBox(height: 4),
          Text(s.t('From platform.openai.com → API keys', 'من platform.openai.com ← API keys'), style: const TextStyle(fontSize: 12)),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: () async {
              if (_anthropic.text.trim().isNotEmpty) await AiKeys.setAnthropic(_anthropic.text);
              if (_openai.text.trim().isNotEmpty) await AiKeys.setOpenai(_openai.text);
              if (context.mounted) Navigator.pop(context);
            },
            child: Text(s.t('Save', 'حفظ')),
          ),
          TextButton(
            onPressed: () async {
              await AiKeys.setAnthropic(null);
              await AiKeys.setOpenai(null);
              if (context.mounted) Navigator.pop(context);
            },
            child: Text(s.t('Remove both keys', 'امسح المفتاحين')),
          ),
        ],
      ),
    );
  }
}

class NotificationSettingsScreen extends StatefulWidget {
  const NotificationSettingsScreen({super.key});

  @override
  State<NotificationSettingsScreen> createState() => _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState extends State<NotificationSettingsScreen> {
  bool _prayers = true, _azkar = true;
  int _before = 10;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final db = AppScope.of(context).db;
    Future.wait([db.getSetting('notify.prayers'), db.getSetting('notify.azkar'), db.getSetting('notify.prayerBefore')]).then((v) {
      if (!mounted) return;
      setState(() {
        _prayers = (v[0] ?? '1') == '1';
        _azkar = (v[1] ?? '1') == '1';
        _before = int.tryParse(v[2] ?? '') ?? 10;
      });
    });
  }

  Future<void> _save() async {
    final scope = AppScope.of(context);
    await scope.db.setSetting('notify.prayers', _prayers ? '1' : '0');
    await scope.db.setSetting('notify.azkar', _azkar ? '1' : '0');
    await scope.db.setSetting('notify.prayerBefore', '$_before');
    await Notifier.instance.requestPermissions();
    await Notifier.instance.schedulePrayers(scope.db, scope.lang);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    return Scaffold(
      appBar: AppBar(title: Text(s.t('Notifications', 'الإشعارات'))),
      body: ListView(
        children: [
          SwitchListTile(
            title: Text(s.t('Prayer times', 'مواقيت الصلاة')),
            subtitle: Text(s.t('Always on time, even in quiet hours', 'في وقتها دايمًا، حتى في أوقات الهدوء')),
            value: _prayers,
            onChanged: (v) => setState(() => _prayers = v),
          ),
          ListTile(
            title: Text(s.t('Remind me before each prayer', 'فكرني قبل كل صلاة')),
            trailing: DropdownButton<int>(
              value: _before,
              items: [for (final m in [0, 5, 10, 15, 20, 30]) DropdownMenuItem(value: m, child: Text(m == 0 ? s.t('Off', 'لا') : '$m min'))],
              onChanged: (v) => setState(() => _before = v ?? _before),
            ),
          ),
          SwitchListTile(
            title: Text(s.t('Azkar after Fajr and Asr', 'الأذكار بعد الفجر والعصر')),
            value: _azkar,
            onChanged: (v) => setState(() => _azkar = v),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: FilledButton(
              onPressed: () async {
                await _save();
                if (context.mounted) Navigator.pop(context);
              },
              child: Text(s.t('Save', 'حفظ')),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(s.t(
              'On Samsung, set Yomi\'s battery use to Unrestricted so alerts arrive on time: Settings → Apps → Yomi → Battery.',
              'على سامسونج، خلي استهلاك البطارية ليومي "غير مقيد" علشان الإشعارات توصل في وقتها: الإعدادات ← التطبيقات ← يومي ← البطارية.',
            ), style: const TextStyle(fontSize: 13)),
          ),
        ],
      ),
    );
  }
}
