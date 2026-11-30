import '../deen/prayer_service.dart';

/// "When" as Claude returns it: what the user *said*, not a computed time.
/// Yomi resolves it locally with its own prayer times and calendar.
class WhenSpec {
  const WhenSpec({this.dayOffset, this.date, this.time, this.prayer, this.prayerRelation, this.partOfDay, this.weekday});

  /// 0 today, 1 tomorrow ("بكرة"), -1 yesterday.
  final int? dayOffset;

  /// yyyy-MM-dd when an explicit date was said.
  final String? date;

  /// HH:mm when an explicit time was said.
  final String? time;

  /// fajr, dhuhr, asr, maghrib, isha ("بعد العصر").
  final String? prayer;

  /// before or after the prayer.
  final String? prayerRelation;

  /// morning, afternoon, evening, night ("بكرة الصبح").
  final String? partOfDay;

  /// 1 = Monday .. 7 = Sunday ("next Sunday").
  final int? weekday;

  bool get isEmpty =>
      dayOffset == null && date == null && time == null && prayer == null && partOfDay == null && weekday == null;

  static WhenSpec fromJson(Map<String, dynamic>? j) => j == null
      ? const WhenSpec()
      : WhenSpec(
          dayOffset: (j['day_offset'] as num?)?.toInt(),
          date: j['date'] as String?,
          time: j['time'] as String?,
          prayer: j['prayer'] as String?,
          prayerRelation: j['prayer_relation'] as String?,
          partOfDay: j['part_of_day'] as String?,
          weekday: (j['weekday'] as num?)?.toInt(),
        );
}

/// Turns a [WhenSpec] into a local DateTime. Returns null if nothing about
/// time was said. "After a prayer" means 15 minutes after it starts;
/// "before" means 30 minutes before.
DateTime? resolveWhen(WhenSpec w, DateTime now, PrayerDay Function(DateTime day) prayersFor) {
  if (w.isEmpty) return null;
  var day = DateTime(now.year, now.month, now.day);

  if (w.date != null) {
    final d = DateTime.tryParse(w.date!);
    if (d != null) day = DateTime(d.year, d.month, d.day);
  } else if (w.weekday != null && w.weekday! >= 1 && w.weekday! <= 7) {
    var diff = (w.weekday! - day.weekday) % 7;
    if (diff == 0) diff = 7; // "next Sunday" said on a Sunday means a week later
    day = day.add(Duration(days: diff));
  } else if (w.dayOffset != null) {
    day = day.add(Duration(days: w.dayOffset!));
  }

  if (w.prayer != null) {
    final p = Prayer.values.where((x) => x.name == w.prayer).firstOrNull;
    if (p != null) {
      var at = prayersFor(day).of(p);
      at = w.prayerRelation == 'before' ? at.subtract(const Duration(minutes: 30)) : at.add(const Duration(minutes: 15));
      // "After Asr" said after today's Asr has passed, with no day given: tomorrow.
      if (at.isBefore(now) && w.dayOffset == null && w.date == null && w.weekday == null) {
        return resolveWhen(
          WhenSpec(dayOffset: 1, prayer: w.prayer, prayerRelation: w.prayerRelation),
          now,
          prayersFor,
        );
      }
      return at;
    }
  }

  if (w.time != null) {
    final m = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(w.time!);
    if (m != null) {
      var at = DateTime(day.year, day.month, day.day, int.parse(m.group(1)!), int.parse(m.group(2)!));
      if (at.isBefore(now) && w.dayOffset == null && w.date == null && w.weekday == null) {
        at = at.add(const Duration(days: 1));
      }
      return at;
    }
  }

  const parts = {'morning': 9, 'afternoon': 14, 'evening': 19, 'night': 21};
  final hour = parts[w.partOfDay] ?? 9;
  return DateTime(day.year, day.month, day.day, hour);
}
