import 'dart:convert';

import 'package:drift/drift.dart' show OrderingTerm, Value;
import 'package:shared_preferences/shared_preferences.dart';

import '../db/database.dart';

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

  static Relation parse(String? s) =>
      Relation.values.firstWhere((r) => r.name == s, orElse: () => Relation.other);
}

class Person {
  const Person({this.id, required this.name, required this.relation, this.city});

  final int? id;
  final String name;
  final Relation relation;

  /// Free text, e.g. "Cairo". Used later to show their local time.
  final String? city;

  Map<String, Object?> toJson() => {'name': name, 'relation': relation.name, 'city': city};

  static Person fromJson(Map<String, Object?> j) => Person(
        name: j['name'] as String,
        relation: Relation.parse(j['relation'] as String?),
        city: j['city'] as String?,
      );
}

class Profile {
  const Profile({required this.name, required this.lang, this.people = const []});

  final String name;

  /// 'en' or 'ar'.
  final String lang;
  final List<Person> people;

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

/// Profile lives in the encrypted database.
class ProfileRepo {
  ProfileRepo(this.db);
  final AppDb db;

  static const _legacyPrefsKey = 'yomi.profile.v1';

  Future<Profile?> load() async {
    await _migrateFromPrefs();
    final name = await db.getSetting('owner.name');
    if (name == null) return null;
    final lang = await db.getSetting('owner.lang') ?? 'en';
    final rows = await (db.select(db.people)..orderBy([(p) => OrderingTerm(expression: p.sort)])).get();
    return Profile(
      name: name,
      lang: lang,
      people: [
        for (final r in rows) Person(id: r.id, name: r.name, relation: Relation.parse(r.relation), city: r.city),
      ],
    );
  }

  Future<Profile> save(Profile p) async {
    await db.transaction(() async {
      await db.setSetting('owner.name', p.name);
      await db.setSetting('owner.lang', p.lang);
      final keep = p.people.where((x) => x.id != null).map((x) => x.id!).toSet();
      await (db.delete(db.people)..where((t) => t.id.isNotIn(keep))).go();
      for (final (i, person) in p.people.indexed) {
        final row = PeopleCompanion(
          name: Value(person.name),
          relation: Value(person.relation.name),
          city: Value(person.city),
          sort: Value(i),
        );
        if (person.id == null) {
          await db.into(db.people).insert(row);
        } else {
          await (db.update(db.people)..where((t) => t.id.equals(person.id!))).write(row);
        }
      }
    });
    return (await load())!;
  }

  /// Phase 0 kept the profile in plain preferences. Move it into the
  /// encrypted database once, then delete the old copy.
  Future<void> _migrateFromPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_legacyPrefsKey);
    if (raw == null) return;
    if (await db.getSetting('owner.name') == null) {
      try {
        await save(Profile.fromJson((jsonDecode(raw) as Map).cast<String, Object?>()));
      } on FormatException {
        // Ignore a broken legacy value.
      }
    }
    await prefs.remove(_legacyPrefsKey);
  }
}
