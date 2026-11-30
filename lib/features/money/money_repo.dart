import 'dart:convert';

import 'package:drift/drift.dart';

import '../../core/db/database.dart';
import 'budget_math.dart';
import 'sms/merchant.dart';
import 'sms/parsed_transaction.dart';

/// Types that count as spending (refunds reduce spending).
const spendTypes = ['purchase', 'transferOut', 'withdrawal', 'refund'];

class MoneyRepo {
  MoneyRepo(this.db);
  final AppDb db;

  static const mainCurrency = 'AED';

  // ---------- settings ----------
  Future<int> monthlyBudget() async => int.tryParse(await db.getSetting('budget.monthly') ?? '') ?? 0;
  Future<int> weeklyBudget() async => int.tryParse(await db.getSetting('budget.weekly') ?? '') ?? 0;
  Future<void> setMonthlyBudget(int minor) => db.setSetting('budget.monthly', '$minor');
  Future<void> setWeeklyBudget(int minor) => db.setSetting('budget.weekly', '$minor');
  Stream<String?> watchBudgetChanges() => db.watchSetting('budget.monthly');

  // ---------- categories ----------
  Stream<List<Category>> watchCategories() =>
      (db.select(db.categories)..orderBy([(c) => OrderingTerm(expression: c.sort)])).watch();

  Future<Category?> categoryByKey(String key) =>
      (db.select(db.categories)..where((c) => c.key.equals(key))).getSingleOrNull();

  Future<void> setCategoryBudget(int categoryId, int? minor) =>
      (db.update(db.categories)..where((c) => c.id.equals(categoryId)))
          .write(CategoriesCompanion(monthlyBudgetMinor: Value(minor)));

  // ---------- transactions ----------
  Stream<List<Txn>> watchRange(DateTime from, DateTime to, {List<String> statuses = const ['confirmed', 'inbox']}) {
    final q = db.select(db.txns)
      ..where((t) => t.occurredAt.isBiggerOrEqualValue(from) & t.occurredAt.isSmallerThanValue(to) & t.status.isIn(statuses))
      ..orderBy([(t) => OrderingTerm(expression: t.occurredAt, mode: OrderingMode.desc)]);
    return q.watch();
  }

  Stream<List<Txn>> watchInbox() {
    final q = db.select(db.txns)
      ..where((t) => t.status.equals('inbox'))
      ..orderBy([(t) => OrderingTerm(expression: t.occurredAt, mode: OrderingMode.desc)]);
    return q.watch();
  }

  Future<int> addManual({
    required int amountMinor,
    required String type,
    String currency = mainCurrency,
    String? merchant,
    int? categoryId,
    DateTime? at,
    String? note,
    String source = 'manual',
  }) {
    final m = merchant == null || merchant.trim().isEmpty ? null : Merchant.normalize(merchant);
    final signed = TxnType.values.byName(type).isOutflow ? -amountMinor.abs() : amountMinor.abs();
    return db.into(db.txns).insert(
          TxnsCompanion.insert(
            amountMinor: signed,
            currency: Value(currency),
            type: type,
            merchantKey: Value(m?.key),
            merchantDisplay: Value(merchant?.trim()),
            categoryId: Value(categoryId),
            occurredAt: at ?? DateTime.now(),
            source: source,
            status: 'confirmed',
            note: Value(note),
          ),
        );
  }

  /// Adds a bank message to the review inbox. Returns false when it was a
  /// duplicate (same message, or same amount and card within 5 minutes).
  Future<bool> importParsed(ParsedTransaction t, {required String source, required String rawBody}) async {
    final hash = _hash(rawBody);
    final exists = await (db.select(db.txns)..where((x) => x.sourceHash.equals(hash))).getSingleOrNull();
    if (exists != null) return false;
    final at = t.occurredAt ?? DateTime.now();
    final signed = t.signedAmount.minor;
    final near = await (db.select(db.txns)
          ..where((x) =>
              x.amountMinor.equals(signed) &
              x.type.equals(t.type.name) &
              x.occurredAt.isBetweenValues(at.subtract(const Duration(minutes: 5)), at.add(const Duration(minutes: 5)))))
        .get();
    final dup = near.any((x) =>
        (t.cardLast4 != null && x.cardLast4 == t.cardLast4) || (t.accountLast4 != null && x.accountLast4 == t.accountLast4));
    if (dup) return false;

    int? categoryId;
    if (t.merchantKey != null) {
      final rule = await (db.select(db.merchantRules)..where((r) => r.merchantKey.equals(t.merchantKey!))).getSingleOrNull();
      categoryId = rule?.categoryId;
    }
    if (categoryId == null && t.type == TxnType.transferOut) {
      categoryId = (await categoryByKey('transfers'))?.id;
    }
    await db.into(db.txns).insert(
          TxnsCompanion.insert(
            amountMinor: signed,
            currency: Value(t.amount.currency),
            type: t.type.name,
            merchantKey: Value(t.merchantKey),
            merchantDisplay: Value(t.merchantDisplay ?? t.location),
            categoryId: Value(categoryId),
            occurredAt: at,
            cardLast4: Value(t.cardLast4),
            accountLast4: Value(t.accountLast4),
            source: source,
            status: 'inbox',
            pending: Value(t.pending),
            sourceHash: Value(hash),
          ),
        );
    return true;
  }

  static String _hash(String s) {
    // FNV-1a 64-bit, enough to recognise the exact same message again.
    var h = 0xcbf29ce484222325;
    for (final b in utf8.encode(s.trim())) {
      h ^= b;
      h = (h * 0x100000001b3) & 0xFFFFFFFFFFFFFFFF;
    }
    return h.toRadixString(16);
  }

  Future<void> confirm(int id, {int? categoryId, int? personId}) async {
    await (db.update(db.txns)..where((t) => t.id.equals(id))).write(
      TxnsCompanion(
        status: const Value('confirmed'),
        categoryId: categoryId == null ? const Value.absent() : Value(categoryId),
        personId: personId == null ? const Value.absent() : Value(personId),
      ),
    );
    if (categoryId != null) await _learn(id, categoryId);
  }

  Future<void> reject(int id) =>
      (db.update(db.txns)..where((t) => t.id.equals(id))).write(const TxnsCompanion(status: Value('rejected')));

  Future<void> delete(int id) => (db.delete(db.txns)..where((t) => t.id.equals(id))).go();

  Future<void> setCategory(int id, int categoryId) async {
    await (db.update(db.txns)..where((t) => t.id.equals(id))).write(TxnsCompanion(categoryId: Value(categoryId)));
    await _learn(id, categoryId);
  }

  /// Remember merchant -> category so the next message from the same
  /// merchant is categorised automatically.
  Future<void> _learn(int txnId, int categoryId) async {
    final t = await (db.select(db.txns)..where((x) => x.id.equals(txnId))).getSingle();
    if (t.merchantKey == null || isTransferService(t.merchantKey!)) return;
    await db.into(db.merchantRules).insertOnConflictUpdate(
          MerchantRulesCompanion.insert(merchantKey: t.merchantKey!, categoryId: categoryId),
        );
  }

  // ---------- totals ----------

  /// Spending (positive number) in the main currency for transactions in
  /// the list. Refunds reduce it; deposits and salary are ignored.
  static int spent(Iterable<Txn> txns) => txns
      .where((t) => t.currency == mainCurrency && spendTypes.contains(t.type) && t.status != 'rejected')
      .fold(0, (sum, t) => sum - t.amountMinor);

  static Map<int?, int> spentByCategory(Iterable<Txn> txns) {
    final out = <int?, int>{};
    for (final t in txns) {
      if (t.currency != mainCurrency || !spendTypes.contains(t.type) || t.status == 'rejected') continue;
      out[t.categoryId] = (out[t.categoryId] ?? 0) - t.amountMinor;
    }
    return out;
  }

  static int spentOnDay(Iterable<Txn> txns, DateTime day) => spent(txns.where((t) =>
      t.occurredAt.year == day.year && t.occurredAt.month == day.month && t.occurredAt.day == day.day));

  static int spentSince(Iterable<Txn> txns, DateTime from) => spent(txns.where((t) => !t.occurredAt.isBefore(from)));

  static int todayAllowance(Iterable<Txn> monthTxns, int monthlyBudget, DateTime now) {
    final todayStart = DateTime(now.year, now.month, now.day);
    final before = spent(monthTxns.where((t) => t.occurredAt.isBefore(todayStart)));
    return BudgetMath.dailyAllowance(monthlyBudget: monthlyBudget, spentBeforeToday: before, today: now);
  }
}
