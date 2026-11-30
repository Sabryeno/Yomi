import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app_scope.dart';
import 'app/shell.dart';
import 'core/db/database.dart';
import 'core/profile/profile.dart';
import 'core/theme/yomi_theme.dart';
import 'features/money/money_repo.dart';
import 'features/money/sms/sms_bridge.dart';
import 'core/notify/notifications.dart';
import 'features/lock/app_lock.dart';
import 'features/onboarding/onboarding_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting();
  final db = await AppDb.openEncrypted();
  runApp(YomiApp(db: db));
}

class YomiApp extends StatefulWidget {
  const YomiApp({super.key, required this.db});
  final AppDb db;

  @override
  State<YomiApp> createState() => _YomiAppState();
}

class _YomiAppState extends State<YomiApp> with WidgetsBindingObserver {
  late final ProfileRepo _profiles = ProfileRepo(widget.db);
  Profile? _profile;
  bool _loading = true;
  String _lang = 'en';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _profiles.load().then((p) {
      if (!mounted) return;
      setState(() {
        _profile = p;
        _lang = p?.lang ?? 'en';
        _loading = false;
      });
      if (p != null) _scheduleNotifications(p.lang);
    });
    _pullBankSms();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _pullBankSms();
  }

  /// Moves bank messages that arrived while the app was closed into the
  /// encrypted database.
  Future<void> _pullBankSms() async {
    if (!SmsBridge.supported) return;
    try {
      await SmsBridge(MoneyRepo(widget.db)).drainQueue();
    } on Object {
      // Never block the app on SMS import.
    }
  }

  Future<void> _scheduleNotifications(String lang) async {
    try {
      await Notifier.instance.schedulePrayers(widget.db, lang);
    } on Object {
      // Notifications are best-effort.
    }
  }

  Future<void> _save(Profile p) async {
    final first = _profile == null;
    final saved = await _profiles.save(p);
    if (first) {
      Notifier.instance.requestPermissions().then((_) => _scheduleNotifications(saved.lang)).ignore();
    }
    if (!mounted) return;
    setState(() {
      _profile = saved;
      _lang = saved.lang;
    });
  }

  @override
  Widget build(BuildContext context) {
    final profile = _profile;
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
          : profile == null
              ? OnboardingScreen(onDone: _save, onLangChanged: (l) => setState(() => _lang = l))
              : AppScope(db: widget.db, profile: profile, saveProfile: _save, child: LockGate(lang: profile.lang, child: const Shell())),
    );
  }
}
