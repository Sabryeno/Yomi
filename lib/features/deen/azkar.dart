import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../../core/db/database.dart';
import 'prayer_service.dart';

class Zikr {
  const Zikr({required this.id, required this.repeat, required this.ar, required this.en});
  final String id;
  final int repeat;

  /// Verbatim Arabic text from Hisn al-Muslim, including the book's own notes.
  final String ar;
  final String en;
}

class AzkarChapter {
  const AzkarChapter({required this.items, required this.sourceBook, required this.sourceUrl});
  final List<Zikr> items;
  final String sourceBook;
  final String sourceUrl;

  static AzkarChapter? _cache;

  static Future<AzkarChapter> load() async {
    if (_cache != null) return _cache!;
    final raw = await rootBundle.loadString('assets/azkar/hisn_almuslim_27.json');
    return _cache = parse(raw);
  }

  static AzkarChapter parse(String raw) {
    final j = jsonDecode(raw) as Map<String, dynamic>;
    final src = j['source'] as Map<String, dynamic>;
    return AzkarChapter(
      sourceBook: '${src['book']} · ${src['chapter']}',
      sourceUrl: src['url_ar'] as String,
      items: [
        for (final x in j['items'] as List)
          Zikr(
            id: x['id'] as String,
            repeat: x['repeat'] as int,
            ar: x['ar'] as String,
            en: x['en'] as String,
          ),
      ],
    );
  }
}

/// Morning set until Asr, evening set from Asr (the book's chapter is the
/// same for both; its own notes say what to change in the evening).
String currentAzkarSet(DateTime now, PrayerDay today) => now.isBefore(today.of(Prayer.asr)) ? 'morning' : 'evening';

class AzkarRepo {
  AzkarRepo(this.db);
  final AppDb db;

  Stream<Map<String, int>> watch(DateTime day, String set) {
    final q = db.select(db.azkarProgress)..where((a) => a.day.equals(dayKey(day)) & a.setKey.equals(set));
    return q.watch().map((rows) => {for (final r in rows) r.zikrId: r.count});
  }

  Future<void> setCount(DateTime day, String set, String zikrId, int count) =>
      db.into(db.azkarProgress).insertOnConflictUpdate(
            AzkarProgressCompanion.insert(day: dayKey(day), setKey: set, zikrId: zikrId, count: count),
          );

  Future<void> reset(DateTime day, String set) =>
      (db.delete(db.azkarProgress)..where((a) => a.day.equals(dayKey(day)) & a.setKey.equals(set))).go();
}

/// How many azkar in the chapter are fully completed.
int completedCount(AzkarChapter c, Map<String, int> progress) =>
    c.items.where((z) => (progress[z.id] ?? 0) >= z.repeat).length;

/// Prayer log helpers.
class PrayerLogRepo {
  PrayerLogRepo(this.db);
  final AppDb db;

  static const statuses = ['onTime', 'congregation', 'late', 'missed'];

  Stream<Map<(String, int), String>> watchRange(DateTime from, DateTime to) {
    final q = db.select(db.prayerLogs)
      ..where((l) => l.day.isBetweenValues(dayKey(from), dayKey(to)));
    return q.watch().map((rows) => {for (final r in rows) (r.day, r.prayer): r.status});
  }

  Future<void> set(DateTime day, Prayer p, String? status) async {
    if (status == null) {
      await (db.delete(db.prayerLogs)..where((l) => l.day.equals(dayKey(day)) & l.prayer.equals(p.index))).go();
    } else {
      await db.into(db.prayerLogs).insertOnConflictUpdate(
            PrayerLogsCompanion.insert(day: dayKey(day), prayer: p.index, status: status),
          );
    }
  }
}

/// "5/5 today" style count: prayed = any status except missed.
int prayedCount(Map<(String, int), String> logs, DateTime day) {
  final k = dayKey(day);
  return Prayer.values.where((p) {
    final s = logs[(k, p.index)];
    return s != null && s != 'missed';
  }).length;
}
