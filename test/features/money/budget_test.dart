import 'package:flutter_test/flutter_test.dart';
import 'package:yomi/core/db/database.dart';
import 'package:yomi/core/money/money.dart';
import 'package:yomi/features/money/budget_math.dart';
import 'package:yomi/features/money/money_repo.dart';
import 'package:yomi/features/money/sms/sms_parser.dart';

void main() {
  group('budget math', () {
    test('daily allowance spreads what is left over the remaining days', () {
      // 30-day month, 3000 AED budget, 1000 spent before the 11th:
      // 2000 left over 20 days (11th..30th) = 100 AED/day.
      expect(
        BudgetMath.dailyAllowance(monthlyBudget: 300000, spentBeforeToday: 100000, today: DateTime(2026, 11, 11)),
        10000,
      );
    });

    test('allowance on the last day is everything left', () {
      expect(BudgetMath.dailyAllowance(monthlyBudget: 300000, spentBeforeToday: 290000, today: DateTime(2026, 11, 30)), 10000);
    });

    test('allowance never goes negative', () {
      expect(BudgetMath.dailyAllowance(monthlyBudget: 100, spentBeforeToday: 500, today: DateTime(2026, 11, 3)), 0);
    });

    test('alerts at 80% and 100%', () {
      expect(BudgetMath.alertLevel(79, 100), isNull);
      expect(BudgetMath.alertLevel(80, 100), 80);
      expect(BudgetMath.alertLevel(100, 100), 100);
      expect(BudgetMath.alertLevel(10, 0), isNull);
    });

    test('week starts on Monday', () {
      expect(BudgetMath.weekStart(DateTime(2026, 11, 29)), DateTime(2026, 11, 23)); // Sunday -> Monday
      expect(BudgetMath.weekStart(DateTime(2026, 11, 23, 15)), DateTime(2026, 11, 23));
    });

    test('formatting', () {
      expect(formatMinor(123456), '1,234.56');
      expect(formatMinor(-4500), '−45');
      expect(formatMinor(100, showSign: true), '+1');
    });
  });

  group('money repo', () {
    late AppDb db;
    late MoneyRepo repo;
    setUp(() {
      db = AppDb.memory();
      repo = MoneyRepo(db);
    });
    tearDown(() => db.close());

    final parser = SmsParser();
    Future<bool> importSms(String body) {
      final r = parser.parse(sender: 'ADCBAlert', body: body) as Parsed;
      return repo.importParsed(r.transaction, source: 'sms', rawBody: body);
    }

    const purchase = 'Debit Card XX1234 linked to account XX555123 was used for AED50.00 '
        'on Nov 22 2026 4:15PM at CARREFOUR MOE 0021, AE. Available Balance AED 1963.60';

    test('the same SMS is imported once', () async {
      expect(await importSms(purchase), isTrue);
      expect(await importSms(purchase), isFalse);
      expect((await repo.watchInbox().first).length, 1);
    });

    test('a notification for the same purchase is a duplicate', () async {
      expect(await importSms(purchase), isTrue);
      final again = parser.parse(sender: 'ADCBAlert', body: purchase.replaceAll('4:15PM', '4:17PM')) as Parsed;
      expect(await repo.importParsed(again.transaction, source: 'notification', rawBody: 'notif $purchase'), isFalse);
    });

    test('categories are learned from corrections', () async {
      await importSms(purchase);
      final first = (await repo.watchInbox().first).single;
      expect(first.categoryId, isNull);
      final groceries = (await repo.categoryByKey('groceries'))!;
      await repo.confirm(first.id, categoryId: groceries.id);

      await importSms(purchase.replaceAll('AED50.00', 'AED80.00').replaceAll('Nov 22', 'Nov 23'));
      final second = (await repo.watchInbox().first).single;
      expect(second.categoryId, groceries.id);
    });

    test('transfers go to the Transfers category', () async {
      await importSms(purchase.replaceAll('CARREFOUR MOE 0021', 'BOTIM MONEY'));
      final t = (await repo.watchInbox().first).single;
      expect(t.categoryId, (await repo.categoryByKey('transfers'))!.id);
    });

    test('spent counts purchases, subtracts refunds and ignores deposits', () async {
      await repo.addManual(amountMinor: 10000, type: 'purchase');
      await repo.addManual(amountMinor: 2500, type: 'refund');
      await repo.addManual(amountMinor: 500000, type: 'deposit');
      final now = DateTime.now();
      final txns = await repo.watchRange(DateTime(now.year, now.month, 1), DateTime(now.year, now.month + 1, 1)).first;
      expect(MoneyRepo.spent(txns), 7500);
      expect(MoneyRepo.spentOnDay(txns, now), 7500);
    });

    test('money parsing stays exact', () {
      expect(Money.parse('1034.72', 'AED').minor, 103472);
    });
  });
}
