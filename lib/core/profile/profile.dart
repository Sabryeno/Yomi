import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Relations the user can pick when adding a person. Names are never
/// built into the app: every user enters their own people on first launch.
enum Relation {
  spouse,
  son,
  daughter,
  mother,
  father,
  brother,
  sister,
  friend,
  other;

  String label(String lang) => (lang == 'ar' ? _ar : _en)[index];

  static const _en = ['Spouse', 'Son', 'Daughter', 'Mother', 'Father', 'Brother', 'Sister', 'Friend', 'Other'];
  static const _ar = ['الزوج / الزوجة', 'ابن', 'ابنة', 'الأم', 'الأب', 'أخ', 'أخت', 'صديق', 'آخر'];

  /// Household members live with the user; the rest are "Parents & siblings".
  bool get isHousehold => this == spouse || this == son || this == daughter;
}

class Person {
  const Person({required this.name, required this.relation, this.city});

  final String name;
  final Relation relation;

  /// Free text, e.g. "Cairo". Used later to show their local time.
  final String? city;

  Map<String, Object?> toJson() => {'name': name, 'relation': relation.name, 'city': city};

  static Person fromJson(Map<String, Object?> j) => Person(
        name: j['name'] as String,
        relation: Relation.values.firstWhere(
          (r) => r.name == j['relation'],
          orElse: () => Relation.other,
        ),
        city: j['city'] as String?,
      );
}

class Profile {
  const Profile({required this.name, required this.lang, this.people = const []});

  final String name;

  /// 'en' or 'ar'.
  final String lang;
  final List<Person> people;

  Profile copyWith({String? name, String? lang, List<Person>? people}) =>
      Profile(name: name ?? this.name, lang: lang ?? this.lang, people: people ?? this.people);

  Map<String, Object?> toJson() =>
      {'name': name, 'lang': lang, 'people': people.map((p) => p.toJson()).toList()};

  static Profile fromJson(Map<String, Object?> j) => Profile(
        name: j['name'] as String,
        lang: (j['lang'] as String?) ?? 'en',
        people: ((j['people'] as List?) ?? const [])
            .map((p) => Person.fromJson((p as Map).cast<String, Object?>()))
            .toList(),
      );
}

/// Phase 0 storage. Moves into the encrypted database in Phase 1.
class ProfileStore {
  static const _key = 'yomi.profile.v1';

  static Future<Profile?> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) return null;
    try {
      return Profile.fromJson((jsonDecode(raw) as Map).cast<String, Object?>());
    } on Object {
      return null;
    }
  }

  static Future<void> save(Profile p) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(p.toJson()));
  }
}
