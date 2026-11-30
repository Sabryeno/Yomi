import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yomi/features/deen/azkar.dart';
import 'package:yomi/features/deen/prayer_service.dart';
import 'package:yomi/features/plan/goals_logic.dart';

void main() {
  group('goals roll-up', () {
    test('leaf with numeric target', () {
      final p = rollUpProgress([const GoalNode(id: 1, targetValue: 50000, current: 12500)]);
      expect(p[1], .25);
    });

    test('parent is the average of its children, recursively', () {
      final p = rollUpProgress(const [
        GoalNode(id: 1, current: 0), // 5-year goal
        GoalNode(id: 2, parentId: 1, current: 100), // yearly: done
        GoalNode(id: 3, parentId: 1, current: 0), // yearly with children
        GoalNode(id: 4, parentId: 3, targetValue: 10, current: 5), // monthly: 50%
        GoalNode(id: 5, parentId: 3, current: 0), // monthly: 0%
      ]);
      expect(p[3], .25);
      expect(p[1], closeTo(.625, 1e-9));
    });

    test('progress is capped at 100% and cycles do not hang', () {
      final p = rollUpProgress(const [
        GoalNode(id: 1, targetValue: 10, current: 50),
        GoalNode(id: 2, parentId: 3, current: 10),
        GoalNode(id: 3, parentId: 2, current: 10),
      ]);
      expect(p[1], 1.0);
      expect(p.containsKey(2), isTrue);
    });
  });

  group('prayer times', () {
    // Times are checked in the city's own clock, whatever the test machine's
    // timezone is, by converting with the city's UTC offset.
    DateTime inDubai(DateTime t) => t.toUtc().add(const Duration(hours: 4));

    test('Dubai, 30 Nov 2026: in the expected window and in order', () {
      final day = prayerDay(PrayerSettings(city: cityByKey('dubai')), DateTime(2026, 11, 30));
      final t = day.times.map(inDubai).toList();
      int minutes(DateTime d) => d.hour * 60 + d.minute;
      // Reference ranges for late November in Dubai (±10 minutes).
      expect(minutes(t[0]), inInclusiveRange(5 * 60 + 15, 5 * 60 + 35)); // Fajr ~05:25
      expect(minutes(t[1]), inInclusiveRange(12 * 60 + 2, 12 * 60 + 20)); // Dhuhr ~12:11
      expect(minutes(t[2]), inInclusiveRange(15 * 60 + 2, 15 * 60 + 20)); // Asr ~15:11
      expect(minutes(t[3]), inInclusiveRange(17 * 60 + 22, 17 * 60 + 40)); // Maghrib ~17:31
      expect(minutes(t[4]), inInclusiveRange(18 * 60 + 38, 18 * 60 + 58)); // Isha ~18:48
      for (var i = 1; i < 5; i++) {
        expect(day.times[i].isAfter(day.times[i - 1]), isTrue);
      }
    });

    test('minute offsets are applied per prayer', () {
      final base = prayerDay(PrayerSettings(city: cityByKey('dubai')), DateTime(2026, 11, 30));
      final moved = prayerDay(PrayerSettings(city: cityByKey('dubai'), offsets: const [2, 0, 0, 0, -3]), DateTime(2026, 11, 30));
      expect(moved.of(Prayer.fajr).difference(base.of(Prayer.fajr)).inMinutes, 2);
      expect(moved.of(Prayer.isha).difference(base.of(Prayer.isha)).inMinutes, -3);
      expect(moved.of(Prayer.dhuhr), base.of(Prayer.dhuhr));
    });

    test('after Isha the next prayer is tomorrow\'s Fajr', () {
      final s = PrayerSettings(city: cityByKey('dubai'));
      final today = prayerDay(s, DateTime(2026, 11, 30));
      final (p, at) = nextPrayer(s, today.of(Prayer.isha).add(const Duration(minutes: 5)));
      expect(p, Prayer.fajr);
      expect(at.isAfter(today.of(Prayer.isha)), isTrue);
    });

    test('Hijri date', () {
      expect(hijriDate(DateTime(2026, 11, 30), 'en'), contains('1448'));
    });
  });

  group('azkar source', () {
    test('chapter is the verbatim Hisn al-Muslim file with repeat counts', () {
      final c = AzkarChapter.parse(File('assets/azkar/hisn_almuslim_27.json').readAsStringSync());
      expect(c.items.length, 24);
      expect(c.sourceUrl, 'https://www.hisnmuslim.com/api/ar/27.json');
      expect(c.items.every((z) => z.repeat >= 1 && z.ar.isNotEmpty), isTrue);
      expect(c.items.firstWhere((z) => z.id == '91').repeat, 100);
    });
  });
}
