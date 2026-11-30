import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../deen/deen_screen.dart';
import '../deen/prayer_service.dart';
import '../family/family_screen.dart';
import '../lock/app_lock.dart';
import '../money/money_screen.dart';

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
