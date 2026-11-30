import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

final _moneyFormat = NumberFormat.currency(locale: 'en_US', symbol: '\$');

String money(num amount) => _moneyFormat.format(amount);

/// "Jordan Moon" -> "JM"
String initials(String name) => name
    .split(' ')
    .where((p) => p.isNotEmpty)
    .take(2)
    .map((p) => p[0].toUpperCase())
    .join();

String firstName(String name) => name.split(' ').first;

/// dates are yyyy-mm-dd or full ISO strings. a plain date gets noon added so timezones can't shift it a day
DateTime toDate(String date) {
  if (date.length == 10) return DateTime.parse('${date}T12:00:00');
  return DateTime.tryParse(date)?.toLocal() ?? DateTime.now();
}

/// today as yyyy-mm-dd in the user's timezone
String today() => DateFormat('yyyy-MM-dd').format(DateTime.now());

String shortDate(String date) =>
    date.isEmpty ? '' : DateFormat('MMM d').format(toDate(date));

String longDate(String date) =>
    date.isEmpty ? '' : DateFormat('MMMM d, y').format(toDate(date));

String dateRange(String start, String end, {bool withYear = false}) {
  final s = shortDate(start);
  final e = shortDate(end);
  final year = withYear ? ', ${toDate(end).year}' : '';
  if (s == e) return '$s$year';
  // "Mar 14 – 18" when it's the same month
  if (s.split(' ').first == e.split(' ').first) {
    return '$s – ${e.split(' ').last}$year';
  }
  return '$s – $e$year';
}

String timeAgo(String date) {
  final mins = DateTime.now().difference(toDate(date)).inMinutes;
  if (mins < 1) return 'just now';
  if (mins < 60) return '$mins min ago';
  final hours = (mins / 60).round();
  if (hours < 24) return '${hours}h ago';
  return shortDate(date);
}

/// splits cents by weight so everything always adds back up to the exact total
List<double> allocate(double total, List<double> weights) {
  final cents = (total * 100).round();
  final sum = weights.fold<double>(0, (a, b) => a + b);
  if (sum <= 0) return weights.map((_) => 0.0).toList();
  final amounts = weights.map((w) => ((cents * w) / sum).floor()).toList();
  var left = cents - amounts.fold<int>(0, (a, b) => a + b);
  for (var i = 0; left > 0 && i < amounts.length; i++) {
    if (weights[i] > 0) {
      amounts[i] += 1;
      left -= 1;
    }
  }
  return amounts.map((c) => c / 100).toList();
}

/// sum of values in cents, back to dollars, so floating point never drifts
double sumCents(Iterable<num> values) =>
    values.fold<int>(0, (sum, v) => sum + (v * 100).round()) / 100;

double round2(num v) => (v * 100).round() / 100;

/// keeps amount boxes to numbers only, like 12.50
class AmountFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final cleaned = newValue.text.replaceAll(RegExp(r'[^\d.]'), '');
    final dot = cleaned.indexOf('.');
    var text = cleaned;
    if (dot >= 0) {
      final decimals = cleaned.substring(dot + 1).replaceAll('.', '');
      text =
          '${cleaned.substring(0, dot)}.${decimals.length > 2 ? decimals.substring(0, 2) : decimals}';
    }
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}

final amountFormatters = <TextInputFormatter>[AmountFormatter()];

final emailPattern = RegExp(r'^\S+@\S+\.\S+$');

/// checklist under the password box
final passwordRules = <({String label, bool Function(String) test})>[
  (label: 'At least 8 characters', test: (pw) => pw.length >= 8),
  (label: 'One capital letter', test: (pw) => RegExp(r'[A-Z]').hasMatch(pw)),
  (label: 'One number', test: (pw) => RegExp(r'\d').hasMatch(pw)),
  (
    label: 'One special character',
    test: (pw) => RegExp(r'[^A-Za-z0-9]').hasMatch(pw),
  ),
];

String passwordProblem(String password) {
  for (final rule in passwordRules) {
    if (!rule.test(password)) {
      return 'Password needs: ${rule.label.toLowerCase()}.';
    }
  }
  return '';
}

/// pulls the token out of a pasted private link like https://host/p/abc123 (or just the token)
String tokenFromLink(String input) {
  final text = input.trim();
  final match = RegExp(r'/p/([^/?#\s]+)').firstMatch(text);
  if (match != null) return match.group(1)!;
  return text.contains('/') ? '' : text;
}
