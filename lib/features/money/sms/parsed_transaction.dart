import '../../../core/money/money.dart';

enum TxnType {
  purchase,
  refund,
  deposit,
  withdrawal,
  transferOut,
  transferIn,
  salary;

  /// True when money leaves the account.
  bool get isOutflow =>
      this == purchase || this == withdrawal || this == transferOut;
}

enum TxnSource { sms, notification, manual, voice }

/// A transaction read from a bank message. It is not saved directly:
/// it lands in the "Inbox to review" first.
class ParsedTransaction {
  const ParsedTransaction({
    required this.bankId,
    required this.ruleId,
    required this.type,
    required this.amount,
    this.merchantKey,
    this.merchantDisplay,
    this.location,
    this.cardLast4,
    this.accountLast4,
    this.occurredAt,
    this.availableBalance,
    this.pending = false,
    this.needsRecipient = false,
  });

  final String bankId;

  /// Which rule matched, for debugging in the parser test screen.
  final String ruleId;
  final TxnType type;

  /// Always positive. Use [signedAmount] for the direction.
  final Money amount;

  /// Normalised key used to learn categories, e.g. `PLAYTOMIC.IO`.
  final String? merchantKey;

  /// Friendly name shown in the app, e.g. `Playtomic.io`.
  final String? merchantDisplay;

  /// Where a deposit or withdrawal happened, e.g. a CDM branch code.
  final String? location;
  final String? cardLast4;
  final String? accountLast4;

  /// Local wall-clock time from the message, or null if the message had none.
  final DateTime? occurredAt;
  final Money? availableBalance;

  /// For refunds that will be credited later.
  final bool pending;

  /// For money-transfer services: ask which of the user's people it was sent to.
  final bool needsRecipient;

  Money get signedAmount => type.isOutflow ? -amount : amount;
}
