import 'banks/adcb.dart';
import 'parsed_transaction.dart';

/// One bank's set of rules. Each bank gets its own file in `banks/`.
abstract class BankRuleSet {
  String get bankId;

  /// Sender IDs that are allowed through, compared case-insensitively.
  Set<String> get senders;

  /// Returns null if no rule matched.
  ParsedTransaction? parse(String body);
}

sealed class SmsParseResult {
  const SmsParseResult();
}

/// The sender is not a whitelisted bank. The message must be dropped
/// immediately and never stored.
class NotWhitelisted extends SmsParseResult {
  const NotWhitelisted();
}

/// From a known bank but no rule understood it (an OTP, a promo, or a new
/// format). Candidate for the optional AI fallback.
class Unparsed extends SmsParseResult {
  const Unparsed(this.bankId);
  final String bankId;
}

class Parsed extends SmsParseResult {
  const Parsed(this.transaction);
  final ParsedTransaction transaction;
}

class SmsParser {
  SmsParser([List<BankRuleSet>? banks]) : banks = banks ?? [AdcbRuleSet()];

  final List<BankRuleSet> banks;

  BankRuleSet? bankForSender(String sender) {
    final s = sender.trim().toUpperCase();
    for (final bank in banks) {
      if (bank.senders.any((x) => x.toUpperCase() == s)) return bank;
    }
    return null;
  }

  SmsParseResult parse({required String sender, required String body}) {
    final bank = bankForSender(sender);
    if (bank == null) return const NotWhitelisted();
    final normalized = body.replaceAll(RegExp(r'\s+'), ' ').trim();
    final txn = bank.parse(normalized);
    return txn == null ? Unparsed(bank.bankId) : Parsed(txn);
  }
}
