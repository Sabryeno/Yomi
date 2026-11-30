import 'dart:io';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../features/deen/prayer_service.dart';
import '../db/database.dart';

/// Local notifications: prayers (before and at the time), azkar after Fajr
/// and after Asr, and task reminders. Everything is scheduled on the phone.
class Notifier {
  Notifier._();
  static final instance = Notifier._();

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;
  String timezoneName = 'Asia/Dubai';

  static bool get supported => Platform.isAndroid;

  // Notification id ranges.
  static const _prayerBase = 1000; // + day*10 + prayer*2 (+1 for "before")
  static const _azkarBase = 2000; // + day*2
  static const _taskBase = 100000; // + task id

  Future<void> init() async {
    if (!supported || _ready) return;
    tzdata.initializeTimeZones();
    try {
      timezoneName = (await FlutterTimezone.getLocalTimezone()).identifier;
    } on Object {
      // keep default
    }
    tz.setLocalLocation(tz.getLocation(timezoneName));
    await _plugin.initialize(
      settings: const InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher')),
    );
    _ready = true;
  }

  Future<void> requestPermissions() async {
    if (!supported) return;
    await init();
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    await android?.requestNotificationsPermission();
    await android?.requestExactAlarmsPermission();
  }

  static const _prayerChannel = AndroidNotificationDetails(
    'prayers',
    'Prayer times',
    channelDescription: 'Before and at each prayer time',
    importance: Importance.high,
    priority: Priority.high,
    category: AndroidNotificationCategory.reminder,
  );
  static const _azkarChannel = AndroidNotificationDetails('azkar', 'Azkar', channelDescription: 'Morning and evening azkar');
  static const _taskChannel = AndroidNotificationDetails(
    'reminders',
    'Reminders',
    channelDescription: 'Task and voice-note reminders',
    importance: Importance.high,
    priority: Priority.high,
  );

  Future<void> _at(int id, DateTime when, String title, String body, AndroidNotificationDetails channel) async {
    if (when.isBefore(DateTime.now())) return;
    try {
      await _plugin.zonedSchedule(
        id: id,
        scheduledDate: tz.TZDateTime.from(when, tz.local),
        notificationDetails: NotificationDetails(android: channel),
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        title: title,
        body: body,
      );
    } on Object {
      // Exact alarms not allowed yet: fall back to inexact.
      await _plugin.zonedSchedule(
        id: id,
        scheduledDate: tz.TZDateTime.from(when, tz.local),
        notificationDetails: NotificationDetails(android: channel),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        title: title,
        body: body,
      );
    }
  }

  /// Schedules the next 7 days of prayer and azkar notifications. Called on
  /// app start and whenever prayer settings change.
  Future<void> schedulePrayers(AppDb db, String lang) async {
    if (!supported) return;
    await init();
    final settings = await PrayerSettings.load(db);
    final beforeMin = int.tryParse(await db.getSetting('notify.prayerBefore') ?? '') ?? 10;
    final prayersOn = (await db.getSetting('notify.prayers') ?? '1') == '1';
    final azkarOn = (await db.getSetting('notify.azkar') ?? '1') == '1';
    final ar = lang == 'ar';
    final now = DateTime.now();
    for (var d = 0; d < 7; d++) {
      final day = prayerDay(settings, DateTime(now.year, now.month, now.day).add(Duration(days: d)));
      for (final p in Prayer.values) {
        final id = _prayerBase + d * 10 + p.index * 2;
        await _plugin.cancel(id: id);
        await _plugin.cancel(id: id + 1);
        if (!prayersOn) continue;
        final name = p.label(lang);
        await _at(id, day.of(p), ar ? 'حان وقت $name' : 'Time for $name', ar ? 'الله أكبر' : 'Allahu Akbar', _prayerChannel);
        if (beforeMin > 0) {
          await _at(
            id + 1,
            day.of(p).subtract(Duration(minutes: beforeMin)),
            ar ? '$name بعد $beforeMin دقيقة' : '$name in $beforeMin minutes',
            settings.city.name(lang),
            _prayerChannel,
          );
        }
      }
      await _plugin.cancel(id: _azkarBase + d * 2);
      await _plugin.cancel(id: _azkarBase + d * 2 + 1);
      if (azkarOn) {
        await _at(_azkarBase + d * 2, day.of(Prayer.fajr).add(const Duration(minutes: 30)),
            ar ? 'أذكار الصباح' : 'Morning azkar', ar ? 'خد دقايق لأذكار الصباح' : 'A few minutes for the morning azkar', _azkarChannel);
        await _at(_azkarBase + d * 2 + 1, day.of(Prayer.asr).add(const Duration(minutes: 20)),
            ar ? 'أذكار المساء' : 'Evening azkar', ar ? 'خد دقايق لأذكار المساء' : 'A few minutes for the evening azkar', _azkarChannel);
      }
    }
  }

  Future<void> scheduleTask(int taskId, String title, DateTime when, String lang) async {
    if (!supported) return;
    await init();
    await _at(_taskBase + taskId, when, title, lang == 'ar' ? 'تذكير من يومي' : 'Reminder from Yomi', _taskChannel);
  }

  Future<void> cancelTask(int taskId) async {
    if (!supported || !_ready) return;
    await _plugin.cancel(id: _taskBase + taskId);
  }
}
