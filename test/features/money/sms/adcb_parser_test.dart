// Sample messages follow the real ADCBAlert formats, but every amount,
// card number and account number has been changed.
import 'package:flutter_test/flutter_test.dart';
import 'package:yomi/core/money/money.dart';
import 'package:yomi/features/money/sms/dedupe.dart';
import 'package:yomi/features/money/sms/message_date.dart';
import 'package:yomi/features/money/sms/parsed_transaction.dart';
import 'package:yomi/features/money/sms/sms_parser.dart';

ParsedTransaction parseOk(String body, {String sender = 'ADCBAlert'}) {
  final r = SmsParser().parse(sender: sender, body: body);
  expect(r, isA<Parsed>(), reason: 'should parse: $body');
  return (r as Parsed).transaction;
}

void main() {
  group('ADCB card purchase', () {
    test('Botim Money is a transfer that needs a recipient', () {
      final t = parseOk(
        'Debit Card XX1234 linked to account XX555123 was used for AED875.10 '
        'on Nov 22 2026 4:15PM at BOTIM MONEY, AE. Available Balance AED 1963.60',
      );
      expect(t.ruleId, 'adcb.card_used');
      expect(t.type, TxnType.transferOut);
      expect(t.needsRecipient, isTrue);
      expect(t.amount, const Money(87510, 'AED'));
      expect(t.signedAmount, const Money(-87510, 'AED'));
      expect(t.cardLast4, '1234');
      expect(t.accountLast4, '5123');
      expect(t.merchantKey, 'BOTIM MONEY');
      expect(t.merchantDisplay, 'Botim Money');
      expect(t.occurredAt, DateTime(2026, 11, 22, 16, 15));
      expect(t.availableBalance, const Money(196360, 'AED'));
    });

    test('a normal shop is a purchase', () {
      final t = parseOk(
        'Debit Card XX1234 linked to account XX555123 was used for AED 1,212.40 '
        'on Nov 23 2026 12:05AM at CARREFOUR MOE 0021, AE. Available Balance AED 751.20',
      );
      expect(t.type, TxnType.purchase);
      expect(t.needsRecipient, isFalse);
      expect(t.amount, const Money(121240, 'AED'));
      expect(t.merchantKey, 'CARREFOUR MOE');
      expect(t.occurredAt, DateTime(2026, 11, 23, 0, 5));
    });

    test('works without a balance and with a credit card', () {
      final t = parseOk(
        'Credit Card XX9876 was used for AED45 on Nov 24 2026 12:58PM at TALABAT, AE',
      );
      expect(t.type, TxnType.purchase);
      expect(t.cardLast4, '9876');
      expect(t.accountLast4, isNull);
      expect(t.availableBalance, isNull);
      expect(t.amount, const Money(4500, 'AED'));
      expect(t.merchantDisplay, 'Talabat');
      expect(t.occurredAt, DateTime(2026, 11, 24, 12, 58));
    });
  });

  group('ADCB refund', () {
    test('pending refund with terminal id stripped', () {
      final t = parseOk(
        'AED 41.50 has been refunded to your Debit Card xxxx1234 on Nov 16, 2026 '
        '13:43:49 by PLAYTOMIC.IO E00894.The amount will be credited to your '
        'account within 2-3 working days.',
      );
      expect(t.ruleId, 'adcb.refund');
      expect(t.type, TxnType.refund);
      expect(t.pending, isTrue);
      expect(t.amount, const Money(4150, 'AED'));
      expect(t.signedAmount.minor, 4150);
      expect(t.cardLast4, '1234');
      expect(t.merchantKey, 'PLAYTOMIC.IO');
      expect(t.merchantDisplay, 'Playtomic.io');
      expect(t.occurredAt, DateTime(2026, 11, 16, 13, 43, 49));
    });
  });

  group('ADCB cash deposit', () {
    test('CDM deposit with balance', () {
      final t = parseOk(
        'AED1500 has been deposited via CDM in your account XXX555123 on Nov 18 '
        '2026 11:31 at AAEIriseTwr. Available Balance is AED1653.42.',
      );
      expect(t.ruleId, 'adcb.deposit_cdm');
      expect(t.type, TxnType.deposit);
      expect(t.amount, const Money(150000, 'AED'));
      expect(t.accountLast4, '5123');
      expect(t.cardLast4, isNull);
      expect(t.location, 'AAEIriseTwr');
      expect(t.occurredAt, DateTime(2026, 11, 18, 11, 31));
      expect(t.availableBalance, const Money(165342, 'AED'));
    });

    test('extra spaces and line breaks are tolerated', () {
      final t = parseOk(
        'AED2400 has been deposited via CDM in your account\nXXX555123 on Nov 21 '
        '2026 22:11 at DCCBr1.  Available Balance is AED3050.31.',
      );
      expect(t.amount, const Money(240000, 'AED'));
      expect(t.location, 'DCCBr1');
      expect(t.occurredAt, DateTime(2026, 11, 21, 22, 11));
    });
  });

  group('whitelist and unknown messages', () {
    test('non-bank senders are rejected', () {
      final r = SmsParser().parse(
        sender: 'Talabat',
        body: 'AED1500 has been deposited via CDM in your account XXX555123 on '
            'Nov 18 2026 11:31 at X. Available Balance is AED1.00.',
      );
      expect(r, isA<NotWhitelisted>());
    });

    test('sender match is case-insensitive', () {
      final r = SmsParser().parse(
        sender: 'adcbalert',
        body: 'Credit Card XX9876 was used for AED45 on Nov 24 2026 12:58PM at TALABAT, AE',
      );
      expect(r, isA<Parsed>());
    });

    test('OTPs and promos from the bank are unparsed, not errors', () {
      final r = SmsParser().parse(
        sender: 'ADCBAlert',
        body: 'Your OTP for online purchase is 123456. Do not share it.',
      );
      expect(r, isA<Unparsed>());
      expect((r as Unparsed).bankId, 'adcb');
    });
  });

  group('dates', () {
    test('12 PM and 12 AM', () {
      expect(parseMessageDate('Nov 22 2026 12:30PM'), DateTime(2026, 11, 22, 12, 30));
      expect(parseMessageDate('Nov 22 2026 12:30AM'), DateTime(2026, 11, 22, 0, 30));
    });

    test('invalid dates return null', () {
      expect(parseMessageDate('Feb 30 2026 10:00'), isNull);
      expect(parseMessageDate('Nov 22 2026 13:00PM'), isNull);
      expect(parseMessageDate('yesterday'), isNull);
    });
  });

  group('money', () {
    test('parses without floating point errors', () {
      expect(Money.parse('0.1', 'AED').minor, 10);
      expect(Money.parse('1,034.72', 'aed'), const Money(103472, 'AED'));
      expect(Money.parse('1.234', 'KWD').minor, 1234);
      expect(Money.parse('1034.72', 'AED').toString(), 'AED 1034.72');
    });
  });

  group('duplicates', () {
    late ParsedTransaction sms;
    setUpAll(() {
      sms = parseOk(
        'Debit Card XX1234 linked to account XX555123 was used for AED875.10 '
        'on Nov 22 2026 4:15PM at BOTIM MONEY, AE. Available Balance AED 1963.60',
      );
    });

    ParsedTransaction copy({required DateTime at, Money? amount}) =>
        ParsedTransaction(
          bankId: 'adcb',
          ruleId: 'adcb.notification',
          type: sms.type,
          amount: amount ?? sms.amount,
          cardLast4: '1234',
          occurredAt: at,
        );

    test('same card and amount within 5 minutes is a duplicate', () {
      expect(isLikelyDuplicate(sms, copy(at: DateTime(2026, 11, 22, 16, 18))), isTrue);
    });

    test('different amount is not a duplicate', () {
      expect(
        isLikelyDuplicate(
          sms,
          copy(at: DateTime(2026, 11, 22, 16, 15), amount: const Money(100, 'AED')),
        ),
        isFalse,
      );
    });

    test('more than 5 minutes apart is not a duplicate', () {
      expect(isLikelyDuplicate(sms, copy(at: DateTime(2026, 11, 22, 16, 30))), isFalse);
    });
  });
}
