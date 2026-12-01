import 'package:intl/intl.dart';

class Fmt {
  Fmt._();

  static final _number = NumberFormat('#,##0', 'en_US');

  /// PKR whole rupees: 45000 → "Rs 45,000".
  static String pkr(int amount) => 'Rs ${_number.format(amount)}';

  /// Compact PKR used on cards: 150000 → "Rs 1.5 lakh".
  static String pkrCompact(int amount) {
    if (amount >= 10000000) {
      return 'Rs ${_trim(amount / 10000000)} crore';
    }
    if (amount >= 100000) {
      return 'Rs ${_trim(amount / 100000)} lakh';
    }
    return pkr(amount);
  }

  static String _trim(double v) {
    final s = v.toStringAsFixed(v >= 10 ? 0 : 1);
    return s.endsWith('.0') ? s.substring(0, s.length - 2) : s;
  }

  static String number(num value) => _number.format(value);

  static String date(DateTime d) => DateFormat('d MMM yyyy', 'en_US').format(d);

  static String dateTime(DateTime d) =>
      DateFormat('d MMM, h:mm a', 'en_US').format(d);

  static String time(DateTime d) => DateFormat('h:mm a', 'en_US').format(d);

  static String weekday(DateTime d) => DateFormat('EEE', 'en_US').format(d);

  /// Parses user-typed prices like "45,000" or "45000". Returns null if invalid.
  static int? parsePrice(String input) {
    final cleaned = input.replaceAll(RegExp(r'[,\s]'), '');
    return int.tryParse(cleaned);
  }

  /// Short relative age: "now", "5m", "3h", "2d", else a date.
  static String relative(DateTime d, {DateTime? now}) {
    final diff = (now ?? DateTime.now()).difference(d);
    if (diff.inMinutes < 1) return 'now';
    if (diff.inHours < 1) return '${diff.inMinutes}m';
    if (diff.inDays < 1) return '${diff.inHours}h';
    if (diff.inDays < 7) return '${diff.inDays}d';
    return date(d);
  }
}
