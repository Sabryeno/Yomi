/// Money is stored as an integer number of minor units (fils for AED,
/// piastres for EGP) together with an ISO 4217 currency code.
/// Never use doubles for money.
class Money {
  const Money(this.minor, this.currency);

  final int minor;
  final String currency;

  static const Map<String, int> _decimals = {
    'AED': 2,
    'EGP': 2,
    'USD': 2,
    'EUR': 2,
    'SAR': 2,
    'KWD': 3,
    'BHD': 3,
    'OMR': 3,
    'JOD': 3,
  };

  static int decimalsFor(String currency) => _decimals[currency.toUpperCase()] ?? 2;

  /// Parses an amount string such as `1,034.72`, `1000` or `32.99`
  /// without going through floating point.
  static Money parse(String amount, String currency) {
    final code = currency.toUpperCase();
    final decimals = decimalsFor(code);
    final cleaned = amount.replaceAll(',', '').trim();
    final match = RegExp(r'^(\d+)(?:\.(\d+))?$').firstMatch(cleaned);
    if (match == null) {
      throw FormatException('Not an amount: "$amount"');
    }
    final whole = int.parse(match.group(1)!);
    var fraction = match.group(2) ?? '';
    if (fraction.length > decimals) {
      fraction = fraction.substring(0, decimals);
    }
    fraction = fraction.padRight(decimals, '0');
    final factor = _pow10(decimals);
    final minor = whole * factor + (fraction.isEmpty ? 0 : int.parse(fraction));
    return Money(minor, code);
  }

  static int _pow10(int n) {
    var r = 1;
    for (var i = 0; i < n; i++) {
      r *= 10;
    }
    return r;
  }

  Money operator -() => Money(-minor, currency);

  @override
  bool operator ==(Object other) =>
      other is Money && other.minor == minor && other.currency == currency;

  @override
  int get hashCode => Object.hash(minor, currency);

  /// Plain formatting for logs and tests, e.g. `AED 1034.72`.
  @override
  String toString() {
    final decimals = decimalsFor(currency);
    final factor = _pow10(decimals);
    final sign = minor < 0 ? '-' : '';
    final abs = minor.abs();
    final whole = abs ~/ factor;
    final frac = (abs % factor).toString().padLeft(decimals, '0');
    return '$currency $sign$whole${decimals > 0 ? '.$frac' : ''}';
  }
}
