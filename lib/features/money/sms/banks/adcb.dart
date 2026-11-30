import '../../../../core/money/money.dart';
import '../merchant.dart';
import '../message_date.dart';
import '../parsed_transaction.dart';
import '../sms_parser.dart';

/// Abu Dhabi Commercial Bank. Formats taken from real ADCBAlert messages
/// (Nov 2026). Add a rule here whenever a new format shows up in the
/// parser test screen.
class AdcbRuleSet implements BankRuleSet {
  @override
  String get bankId => 'adcb';

  @override
  Set<String> get senders => const {'ADCBAlert', 'ADCB'};

  static const _amt = r'([A-Z]{3})\s?([\d,]+(?:\.\d+)?)';

  // Debit Card XX5911 linked to account XX920001 was used for AED1034.72
  // on Nov 22 2026 4:15PM at BOTIM MONEY, AE. Available Balance AED 1963.60
  static final _cardUsed = RegExp(
    r'^(Debit|Credit) Card X+(\d{4})(?: linked to account X*(\d+))? was used for '
    '$_amt'
    r' on (.+?) at (.+?)\.?(?:\s*Available Balance(?: is)?\s?'
    '$_amt'
    r')?\.?$',
    caseSensitive: false,
  );

  // AED 32.99 has been refunded to your Debit Card xxxx5911 on Nov 16, 2026
  // 13:43:49 by PLAYTOMIC.IO E00894.The amount will be credited to your
  // account within 2-3 working days.
  static final _refund = RegExp(
    '^$_amt'
    r' has been refunded to your (?:Debit|Credit) Card X+(\d{4}) on (.+?) by (.+?)(?:\.\s*(The amount will be credited.*)|\.?)$',
    caseSensitive: false,
  );

  // AED1000 has been deposited via CDM in your account XXX920001 on Nov 18
  // 2026 11:31 at AAEIriseTwr. Available Balance is AED1153.42.
  static final _deposit = RegExp(
    '^$_amt'
    r' has been deposited via (\w+) in your account X*(\d+) on (.+?) at (.+?)\.?(?:\s*Available Balance(?: is)?\s?'
    '$_amt'
    r')?\.?$',
    caseSensitive: false,
  );

  static String _last4(String digits) =>
      digits.length <= 4 ? digits : digits.substring(digits.length - 4);

  @override
  ParsedTransaction? parse(String body) {
    var m = _cardUsed.firstMatch(body);
    if (m != null) {
      final merchant = Merchant.normalize(m.group(7)!);
      final transfer = isTransferService(merchant.key);
      return ParsedTransaction(
        bankId: bankId,
        ruleId: 'adcb.card_used',
        type: transfer ? TxnType.transferOut : TxnType.purchase,
        amount: Money.parse(m.group(5)!, m.group(4)!),
        merchantKey: merchant.key,
        merchantDisplay: merchant.display,
        cardLast4: m.group(2),
        accountLast4: m.group(3) == null ? null : _last4(m.group(3)!),
        occurredAt: parseMessageDate(m.group(6)!),
        availableBalance:
            m.group(8) == null ? null : Money.parse(m.group(9)!, m.group(8)!),
        needsRecipient: transfer,
      );
    }

    m = _refund.firstMatch(body);
    if (m != null) {
      final merchant = Merchant.normalize(m.group(5)!);
      return ParsedTransaction(
        bankId: bankId,
        ruleId: 'adcb.refund',
        type: TxnType.refund,
        amount: Money.parse(m.group(2)!, m.group(1)!),
        merchantKey: merchant.key,
        merchantDisplay: merchant.display,
        cardLast4: m.group(3),
        occurredAt: parseMessageDate(m.group(4)!),
        pending: m.group(6) != null,
      );
    }

    m = _deposit.firstMatch(body);
    if (m != null) {
      return ParsedTransaction(
        bankId: bankId,
        ruleId: 'adcb.deposit_${m.group(3)!.toLowerCase()}',
        type: TxnType.deposit,
        amount: Money.parse(m.group(2)!, m.group(1)!),
        accountLast4: _last4(m.group(4)!),
        occurredAt: parseMessageDate(m.group(5)!),
        location: m.group(6)!.trim(),
        availableBalance:
            m.group(7) == null ? null : Money.parse(m.group(8)!, m.group(7)!),
      );
    }
    return null;
  }
}
