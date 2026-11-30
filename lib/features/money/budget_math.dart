/// Pure budget arithmetic in minor units (fils). Tested in isolation.
class BudgetMath {
  /// What is left to spend per day for the rest of the month, including
  /// today, based on what was spent before today.
  static int dailyAllowance({
    required int monthlyBudget,
    required int spentBeforeToday,
    required DateTime today,
  }) {
    final daysInMonth = DateTime(today.year, today.month + 1, 0).day;
    final daysLeft = daysInMonth - today.day + 1;
    final left = monthlyBudget - spentBeforeToday;
    if (left <= 0) return 0;
    return left ~/ daysLeft;
  }

  /// 0.0 .. any (1.0 = exactly on budget).
  static double usage(int spent, int budget) => budget <= 0 ? 0 : spent / budget;

  /// Alert level for a budget: null, 80 or 100.
  static int? alertLevel(int spent, int budget) {
    if (budget <= 0) return null;
    final u = usage(spent, budget);
    if (u >= 1) return 100;
    if (u >= .8) return 80;
    return null;
  }

  /// Monday-based start of week.
  static DateTime weekStart(DateTime d) {
    final day = DateTime(d.year, d.month, d.day);
    return day.subtract(Duration(days: day.weekday - DateTime.monday));
  }

  static DateTime monthStart(DateTime d) => DateTime(d.year, d.month, 1);

  /// "Can I afford it this month?" for a price, given what is left.
  static bool canAfford({required int price, required int monthlyBudget, required int spentThisMonth}) =>
      monthlyBudget - spentThisMonth >= price;
}

/// Formats minor units for display, e.g. 123456 -> "1,234.56".
String formatMinor(int minor, {int decimals = 2, bool showSign = false}) {
  final neg = minor < 0;
  final abs = minor.abs();
  var factor = 1;
  for (var i = 0; i < decimals; i++) {
    factor *= 10;
  }
  final whole = (abs ~/ factor).toString();
  final buf = StringBuffer();
  for (var i = 0; i < whole.length; i++) {
    if (i > 0 && (whole.length - i) % 3 == 0) buf.write(',');
    buf.write(whole[i]);
  }
  final frac = (abs % factor).toString().padLeft(decimals, '0');
  final sign = neg ? '−' : (showSign && minor > 0 ? '+' : '');
  return '$sign$buf${decimals > 0 && frac != '00' ? '.$frac' : ''}';
}
