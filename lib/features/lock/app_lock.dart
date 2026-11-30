import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/i18n/strings.dart';

/// PIN is stored only as a salted SHA-256 hash in Android Keystore-backed
/// secure storage. Biometrics are optional on top of the PIN.
class LockService {
  LockService({FlutterSecureStorage? storage, LocalAuthentication? auth})
      : _storage = storage ?? const FlutterSecureStorage(),
        _auth = auth ?? LocalAuthentication();

  final FlutterSecureStorage _storage;
  final LocalAuthentication _auth;

  static const _kHash = 'yomi.lock.pinHash';
  static const _kSalt = 'yomi.lock.salt';
  static const _kBio = 'yomi.lock.biometric';

  Future<bool> get enabled async {
    try {
      return await _storage.read(key: _kHash) != null;
    } on Object {
      return false; // secure storage unavailable (e.g. tests)
    }
  }

  Future<bool> get biometricOn async {
    try {
      return await _storage.read(key: _kBio) == '1';
    } on Object {
      return false;
    }
  }

  static String hashPin(String pin, String salt) => sha256.convert(utf8.encode('$salt:$pin')).toString();

  Future<void> setPin(String pin) async {
    final rnd = Random.secure();
    final salt = base64Url.encode(List<int>.generate(16, (_) => rnd.nextInt(256)));
    await _storage.write(key: _kSalt, value: salt);
    await _storage.write(key: _kHash, value: hashPin(pin, salt));
  }

  Future<bool> checkPin(String pin) async {
    final salt = await _storage.read(key: _kSalt);
    final hash = await _storage.read(key: _kHash);
    return salt != null && hash != null && hashPin(pin, salt) == hash;
  }

  Future<void> disable() async {
    await _storage.delete(key: _kHash);
    await _storage.delete(key: _kSalt);
    await _storage.delete(key: _kBio);
  }

  Future<void> setBiometric(bool on) => _storage.write(key: _kBio, value: on ? '1' : '0');

  Future<bool> biometricAvailable() async {
    try {
      return await _auth.canCheckBiometrics && await _auth.isDeviceSupported();
    } on Object {
      return false;
    }
  }

  Future<bool> tryBiometric(String reason) async {
    try {
      return await _auth.authenticate(localizedReason: reason, biometricOnly: true);
    } on Object {
      return false;
    }
  }
}

/// Covers the app until the user unlocks. Re-locks after the app has been
/// in the background for more than a minute.
class LockGate extends StatefulWidget {
  const LockGate({super.key, required this.lang, required this.child, this.service});
  final String lang;
  final Widget child;
  final LockService? service;

  @override
  State<LockGate> createState() => _LockGateState();
}

class _LockGateState extends State<LockGate> with WidgetsBindingObserver {
  late final LockService _lock = widget.service ?? LockService();
  bool _locked = false;
  bool _checked = false;
  DateTime? _pausedAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _lock.enabled.then((on) {
      if (!mounted) return;
      setState(() {
        _locked = on;
        _checked = true;
      });
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) _pausedAt = DateTime.now();
    if (state == AppLifecycleState.resumed && _pausedAt != null) {
      final away = DateTime.now().difference(_pausedAt!);
      _pausedAt = null;
      if (away > const Duration(minutes: 1)) {
        _lock.enabled.then((on) {
          if (on && mounted) setState(() => _locked = true);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_checked) return const Scaffold(body: SizedBox.shrink());
    if (!_locked) return widget.child;
    return LockScreen(lang: widget.lang, service: _lock, onUnlocked: () => setState(() => _locked = false));
  }
}

class LockScreen extends StatefulWidget {
  const LockScreen({super.key, required this.lang, required this.service, required this.onUnlocked});
  final String lang;
  final LockService service;
  final VoidCallback onUnlocked;

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  String _pin = '';
  bool _wrong = false;
  bool _bio = false;

  S get s => S(widget.lang);

  @override
  void initState() {
    super.initState();
    _tryBio();
  }

  Future<void> _tryBio() async {
    if (!await widget.service.biometricOn || !await widget.service.biometricAvailable()) return;
    if (mounted) setState(() => _bio = true);
    if (await widget.service.tryBiometric(s.t('Unlock Yomi', 'افتح يومي'))) widget.onUnlocked();
  }

  Future<void> _press(String d) async {
    if (_pin.length >= 6) return;
    setState(() {
      _pin += d;
      _wrong = false;
    });
    if (_pin.length >= 4 && await widget.service.checkPin(_pin)) {
      widget.onUnlocked();
    } else if (_pin.length == 6) {
      setState(() {
        _pin = '';
        _wrong = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const Spacer(),
            Icon(Icons.lock_outline, size: 40, color: scheme.primary),
            const SizedBox(height: 12),
            Text(s.t('Enter your PIN', 'ادخل الرقم السري'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < 6; i++)
                  Container(
                    margin: const EdgeInsets.all(6),
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: i < _pin.length ? scheme.primary : scheme.onSurface.withValues(alpha: .15),
                    ),
                  ),
              ],
            ),
            SizedBox(
              height: 24,
              child: _wrong ? Text(s.t('Wrong PIN', 'رقم غلط'), style: TextStyle(color: scheme.error)) : null,
            ),
            const Spacer(),
            for (final row in const [
              ['1', '2', '3'],
              ['4', '5', '6'],
              ['7', '8', '9'],
              ['bio', '0', 'del'],
            ])
              Directionality(
                textDirection: TextDirection.ltr,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (final k in row)
                      Padding(
                        padding: const EdgeInsets.all(8),
                        child: SizedBox(
                          width: 72,
                          height: 72,
                          child: switch (k) {
                            'bio' => _bio ? IconButton(icon: const Icon(Icons.fingerprint, size: 32), onPressed: _tryBio) : const SizedBox(),
                            'del' => IconButton(
                                icon: const Icon(Icons.backspace_outlined),
                                onPressed: () => setState(() => _pin = _pin.isEmpty ? '' : _pin.substring(0, _pin.length - 1)),
                              ),
                            _ => TextButton(
                                key: Key('pin-$k'),
                                onPressed: () => _press(k),
                                style: TextButton.styleFrom(shape: const CircleBorder()),
                                child: Text(k, style: const TextStyle(fontSize: 26)),
                              ),
                          },
                        ),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
