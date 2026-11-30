/// Parses the date formats banks use in SMS, for example:
///   `Nov 16, 2026 13:43:49`
///   `Nov 18 2026 11:31`
///   `Nov 22 2026 4:15PM`
/// Returns a local (wall-clock) DateTime, or null if it can't be read.
DateTime? parseMessageDate(String input) {
  final m = RegExp(
    r'^([A-Za-z]{3})[a-z]*\.?\s+(\d{1,2}),?\s+(\d{4})\s+(\d{1,2}):(\d{2})(?::(\d{2}))?\s*([AaPp][Mm])?$',
  ).firstMatch(input.trim());
  if (m == null) return null;
  const months = {
    'jan': 1, 'feb': 2, 'mar': 3, 'apr': 4, 'may': 5, 'jun': 6,
    'jul': 7, 'aug': 8, 'sep': 9, 'oct': 10, 'nov': 11, 'dec': 12,
  };
  final month = months[m.group(1)!.toLowerCase()];
  if (month == null) return null;
  final day = int.parse(m.group(2)!);
  final year = int.parse(m.group(3)!);
  var hour = int.parse(m.group(4)!);
  final minute = int.parse(m.group(5)!);
  final second = int.parse(m.group(6) ?? '0');
  final ampm = m.group(7)?.toUpperCase();
  if (ampm != null) {
    if (hour < 1 || hour > 12) return null;
    if (ampm == 'AM' && hour == 12) hour = 0;
    if (ampm == 'PM' && hour != 12) hour += 12;
  }
  if (day < 1 || day > 31 || hour > 23 || minute > 59 || second > 59) {
    return null;
  }
  final dt = DateTime(year, month, day, hour, minute, second);
  // Reject dates like Feb 30 that DateTime silently rolls over.
  if (dt.month != month || dt.day != day) return null;
  return dt;
}
