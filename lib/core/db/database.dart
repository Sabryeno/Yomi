import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

part 'database.g.dart';

/// Key / value settings: owner name, language, budgets, prayer offsets...
class Settings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

/// The user's own people. Nothing is pre-filled.
class People extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  TextColumn get relation => text()();
  TextColumn get city => text().nullable()();
  IntColumn get sort => integer().withDefault(const Constant(0))();
}

class Categories extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// Stable key for built-in categories, null for user-made ones.
  TextColumn get key => text().nullable().unique()();
  TextColumn get nameEn => text()();
  TextColumn get nameAr => text()();
  IntColumn get color => integer()();

  /// Optional monthly budget for this category, in minor units of the
  /// main currency.
  IntColumn get monthlyBudgetMinor => integer().nullable()();
  IntColumn get sort => integer().withDefault(const Constant(0))();
}

class Txns extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// Signed: negative for money going out.
  IntColumn get amountMinor => integer()();
  TextColumn get currency => text().withDefault(const Constant('AED'))();

  /// TxnType name: purchase, refund, deposit, transferOut...
  TextColumn get type => text()();
  TextColumn get merchantKey => text().nullable()();
  TextColumn get merchantDisplay => text().nullable()();
  IntColumn get categoryId => integer().nullable().references(Categories, #id)();
  DateTimeColumn get occurredAt => dateTime()();
  TextColumn get cardLast4 => text().nullable()();
  TextColumn get accountLast4 => text().nullable()();

  /// sms, notification, manual, voice
  TextColumn get source => text()();

  /// inbox (waiting for review), confirmed, rejected
  TextColumn get status => text()();
  TextColumn get note => text().nullable()();

  /// For transfers: which of the user's people it went to.
  IntColumn get personId => integer().nullable().references(People, #id)();
  BoolColumn get pending => boolean().withDefault(const Constant(false))();

  /// Hash of the original message so the same SMS is never imported twice.
  TextColumn get sourceHash => text().nullable().unique()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

/// Learned from corrections: merchant -> category.
class MerchantRules extends Table {
  TextColumn get merchantKey => text()();
  IntColumn get categoryId => integer().references(Categories, #id)();

  @override
  Set<Column> get primaryKey => {merchantKey};
}

class PrayerLogs extends Table {
  /// yyyy-MM-dd in local time.
  TextColumn get day => text()();

  /// 0 Fajr, 1 Dhuhr, 2 Asr, 3 Maghrib, 4 Isha
  IntColumn get prayer => integer()();

  /// onTime, late, missed, congregation
  TextColumn get status => text()();

  @override
  Set<Column> get primaryKey => {day, prayer};
}

class AzkarProgress extends Table {
  TextColumn get day => text()();

  /// morning or evening
  TextColumn get setKey => text()();
  TextColumn get zikrId => text()();
  IntColumn get count => integer()();

  @override
  Set<Column> get primaryKey => {day, setKey, zikrId};
}

class Goals extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get parentId => integer().nullable().references(Goals, #id)();

  /// daily, weekly, monthly, yearly, y1..y5
  TextColumn get level => text()();

  /// faith, family, health, career, finance, learning, personal
  TextColumn get category => text()();
  TextColumn get title => text()();

  /// Numeric target such as 50000 (AED), or null for a percentage goal.
  IntColumn get targetValue => integer().nullable()();
  TextColumn get unit => text().nullable()();

  /// Progress: a percentage 0..100, or the current value toward [targetValue].
  IntColumn get current => integer().withDefault(const Constant(0))();
  DateTimeColumn get dueDate => dateTime().nullable()();
  TextColumn get notes => text().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

class Tasks extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get title => text()();

  /// personal or work
  TextColumn get space => text().withDefault(const Constant('personal'))();

  /// todo, doing, waiting, done
  TextColumn get status => text().withDefault(const Constant('todo'))();
  DateTimeColumn get due => dateTime().nullable()();
  BoolColumn get top => boolean().withDefault(const Constant(false))();
  IntColumn get personId => integer().nullable().references(People, #id)();
  IntColumn get goalId => integer().nullable().references(Goals, #id)();
  TextColumn get source => text().withDefault(const Constant('manual'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get doneAt => dateTime().nullable()();
}

@DriftDatabase(
  tables: [Settings, People, Categories, Txns, MerchantRules, PrayerLogs, AzkarProgress, Goals, Tasks],
)
class AppDb extends _$AppDb {
  AppDb(super.e);

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
          await _seedCategories();
        },
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );

  Future<void> _seedCategories() async {
    const seed = [
      ('food', 'Food', 'أكل', 0xFF9C6B30),
      ('groceries', 'Groceries', 'بقالة', 0xFF6E8B3D),
      ('transport', 'Transport', 'مواصلات', 0xFF5B6B8C),
      ('family', 'Family', 'العائلة', 0xFFC46B5A),
      ('kids', 'Kids', 'الأطفال', 0xFFD08C60),
      ('home', 'Home', 'البيت', 0xFF7A6A55),
      ('bills', 'Bills', 'فواتير', 0xFF4F6D7A),
      ('health', 'Health', 'صحة', 0xFF2E7D74),
      ('shopping', 'Shopping', 'تسوق', 0xFF7A4E7E),
      ('charity', 'Charity / Sadaqa', 'صدقة', 0xFF3E8E5A),
      ('transfers', 'Transfers', 'تحويلات', 0xFF8A7F3A),
      ('other', 'Other', 'أخرى', 0xFF8A8F84),
    ];
    await batch((b) {
      for (final (i, (key, en, ar, color)) in seed.indexed) {
        b.insert(
          categories,
          CategoriesCompanion.insert(key: Value(key), nameEn: en, nameAr: ar, color: color, sort: Value(i)),
        );
      }
    });
  }

  // ---------- settings ----------
  Future<String?> getSetting(String key) async =>
      (await (select(settings)..where((s) => s.key.equals(key))).getSingleOrNull())?.value;

  Future<void> setSetting(String key, String value) =>
      into(settings).insertOnConflictUpdate(SettingsCompanion.insert(key: key, value: value));

  Stream<String?> watchSetting(String key) =>
      (select(settings)..where((s) => s.key.equals(key))).watchSingleOrNull().map((s) => s?.value);

  // ---------- opening ----------

  /// Opens the encrypted on-device database. The key is random, created on
  /// first launch and kept in Android Keystore via flutter_secure_storage.
  static Future<AppDb> openEncrypted() async {
    const storage = FlutterSecureStorage();
    var key = await storage.read(key: 'yomi.db.key');
    if (key == null) {
      final rnd = Random.secure();
      key = base64Url.encode(List<int>.generate(32, (_) => rnd.nextInt(256))).replaceAll('=', '');
      await storage.write(key: 'yomi.db.key', value: key);
    }
    final dir = await getApplicationSupportDirectory();
    final file = File(p.join(dir.path, 'yomi.sqlite'));
    final dbKey = key;
    return AppDb(
      NativeDatabase.createInBackground(
        file,
        setup: (raw) {
          // base64url has no quotes, so this is safe to inline.
          raw.execute("PRAGMA key = '$dbKey';");
          // Fails fast with a clear error if the key is wrong.
          raw.execute('SELECT count(*) FROM sqlite_master;');
        },
      ),
    );
  }

  /// In-memory database for tests.
  factory AppDb.memory() => AppDb(NativeDatabase.memory());
}
