import 'package:adhan/adhan.dart';
import 'package:hijri/hijri_calendar.dart';

import '../../core/db/database.dart';

enum Prayer { fajr, dhuhr, asr, maghrib, isha }

extension PrayerNames on Prayer {
  String label(String lang) => (lang == 'ar' ? _ar : _en)[index];
  static const _en = ['Fajr', 'Dhuhr', 'Asr', 'Maghrib', 'Isha'];
  static const _ar = ['الفجر', 'الظهر', 'العصر', 'المغرب', 'العشاء'];
}

/// A city the user can pick, with the calculation method used there.
class City {
  const City(this.key, this.en, this.ar, this.lat, this.lng, this.method);
  final String key;
  final String en;
  final String ar;
  final double lat;
  final double lng;
  final CalculationMethod method;

  String name(String lang) => lang == 'ar' ? ar : en;
}

/// UAE cities use the "Dubai" preset (Fajr 18.2°, Isha 18.2°, small
/// offsets). Per-prayer minute adjustments let the user match the official
/// timetable of their mosque exactly.
const cities = <City>[
  City('dubai', 'Dubai', 'دبي', 25.2048, 55.2708, CalculationMethod.dubai),
  City('abudhabi', 'Abu Dhabi', 'أبوظبي', 24.4539, 54.3773, CalculationMethod.dubai),
  City('sharjah', 'Sharjah', 'الشارقة', 25.3463, 55.4209, CalculationMethod.dubai),
  City('ajman', 'Ajman', 'عجمان', 25.4052, 55.5136, CalculationMethod.dubai),
  City('alain', 'Al Ain', 'العين', 24.2075, 55.7447, CalculationMethod.dubai),
  City('rak', 'Ras Al Khaimah', 'رأس الخيمة', 25.8007, 55.9762, CalculationMethod.dubai),
  City('fujairah', 'Fujairah', 'الفجيرة', 25.1288, 56.3265, CalculationMethod.dubai),
  City('cairo', 'Cairo', 'القاهرة', 30.0444, 31.2357, CalculationMethod.egyptian),
  City('alexandria', 'Alexandria', 'الإسكندرية', 31.2001, 29.9187, CalculationMethod.egyptian),
  City('riyadh', 'Riyadh', 'الرياض', 24.7136, 46.6753, CalculationMethod.umm_al_qura),
  City('jeddah', 'Jeddah', 'جدة', 21.4858, 39.1925, CalculationMethod.umm_al_qura),
  City('makkah', 'Makkah', 'مكة المكرمة', 21.3891, 39.8579, CalculationMethod.umm_al_qura),
  City('doha', 'Doha', 'الدوحة', 25.2854, 51.5310, CalculationMethod.qatar),
  City('kuwait', 'Kuwait City', 'الكويت', 29.3759, 47.9774, CalculationMethod.kuwait),
  City('muscat', 'Muscat', 'مسقط', 23.5880, 58.3829, CalculationMethod.umm_al_qura),
  City('manama', 'Manama', 'المنامة', 26.2285, 50.5860, CalculationMethod.umm_al_qura),
  City('amman', 'Amman', 'عمّان', 31.9454, 35.9284, CalculationMethod.muslim_world_league),
  City('london', 'London', 'لندن', 51.5072, -0.1276, CalculationMethod.muslim_world_league),
];

City cityByKey(String? key) => cities.firstWhere((c) => c.key == key, orElse: () => cities.first);

class PrayerSettings {
  const PrayerSettings({required this.city, this.offsets = const [0, 0, 0, 0, 0]});
  final City city;

  /// Extra minutes per prayer (Fajr, Dhuhr, Asr, Maghrib, Isha).
  final List<int> offsets;

  static Future<PrayerSettings> load(AppDb db) async {
    final city = cityByKey(await db.getSetting('prayer.city'));
    final raw = await db.getSetting('prayer.offsets');
    final offsets = raw == null
        ? const [0, 0, 0, 0, 0]
        : raw.split(',').map((x) => int.tryParse(x) ?? 0).toList();
    return PrayerSettings(city: city, offsets: offsets.length == 5 ? offsets : const [0, 0, 0, 0, 0]);
  }

  Future<void> save(AppDb db) async {
    await db.setSetting('prayer.city', city.key);
    await db.setSetting('prayer.offsets', offsets.join(','));
  }
}

class PrayerDay {
  const PrayerDay(this.date, this.times, this.sunrise);
  final DateTime date;

  /// Indexed by [Prayer.index], in device-local time.
  final List<DateTime> times;
  final DateTime sunrise;

  DateTime of(Prayer p) => times[p.index];
}

PrayerDay prayerDay(PrayerSettings s, DateTime date) {
  final params = s.city.method.getParameters()..madhab = Madhab.shafi;
  params.adjustments = PrayerAdjustments(
    fajr: s.offsets[0],
    dhuhr: s.offsets[1],
    asr: s.offsets[2],
    maghrib: s.offsets[3],
    isha: s.offsets[4],
  );
  final pt = PrayerTimes(
    Coordinates(s.city.lat, s.city.lng),
    DateComponents(date.year, date.month, date.day),
    params,
  );
  return PrayerDay(
    DateTime(date.year, date.month, date.day),
    [pt.fajr.toLocal(), pt.dhuhr.toLocal(), pt.asr.toLocal(), pt.maghrib.toLocal(), pt.isha.toLocal()],
    pt.sunrise.toLocal(),
  );
}

/// The next prayer after [now], looking into tomorrow after Isha.
(Prayer, DateTime) nextPrayer(PrayerSettings s, DateTime now) {
  final today = prayerDay(s, now);
  for (final p in Prayer.values) {
    if (today.of(p).isAfter(now)) return (p, today.of(p));
  }
  final tomorrow = prayerDay(s, now.add(const Duration(days: 1)));
  return (Prayer.fajr, tomorrow.of(Prayer.fajr));
}

String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Hijri date (Umm al-Qura) with an optional ±1 day adjustment.
String hijriDate(DateTime date, String lang, {int adjustDays = 0}) {
  final h = HijriCalendar.fromDate(date.add(Duration(days: adjustDays)));
  const en = [
    'Muharram', 'Safar', 'Rabi I', 'Rabi II', 'Jumada I', 'Jumada II',
    'Rajab', 'Shaban', 'Ramadan', 'Shawwal', 'Dhul Qadah', 'Dhul Hijjah',
  ];
  const ar = [
    'محرم', 'صفر', 'ربيع الأول', 'ربيع الآخر', 'جمادى الأولى', 'جمادى الآخرة',
    'رجب', 'شعبان', 'رمضان', 'شوال', 'ذو القعدة', 'ذو الحجة',
  ];
  final month = (lang == 'ar' ? ar : en)[h.hMonth - 1];
  return '${h.hDay} $month ${h.hYear}';
}
