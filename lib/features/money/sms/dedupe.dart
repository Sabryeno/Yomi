import 'parsed_transaction.dart';

/// ADCB often sends the same purchase twice: once as SMS and once as an app
/// notification. Two records are the same transaction when they have the same
/// type, amount and card (or account), within [window] of each other.
bool isLikelyDuplicate(
  ParsedTransaction a,
  ParsedTransaction b, {
  Duration window = const Duration(minutes: 5),
}) {
  if (a.type != b.type || a.amount != b.amount) return false;
  final sameCard = a.cardLast4 != null && a.cardLast4 == b.cardLast4;
  final sameAccount = a.accountLast4 != null && a.accountLast4 == b.accountLast4;
  if (!sameCard && !sameAccount) return false;
  final ta = a.occurredAt, tb = b.occurredAt;
  if (ta == null || tb == null) return false;
  return ta.difference(tb).abs() <= window;
}
