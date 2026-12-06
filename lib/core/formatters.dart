import 'package:intl/intl.dart';

final _rupiah = NumberFormat.currency(
  locale: 'id_ID',
  symbol: 'Rp',
  decimalDigits: 0,
);
final _decimal = NumberFormat.decimalPattern('id_ID');
final _date = DateFormat('d MMM yyyy', 'id_ID');
final _dayHeader = DateFormat('EEEE, d MMM yyyy', 'id_ID');
final _month = DateFormat('MMMM yyyy', 'id_ID');
final _shortMonth = DateFormat('MMM', 'id_ID');
final _dayMonth = DateFormat('dd/MM');
final _weekday = DateFormat('EEEE', 'id_ID');
final _transactionDate = DateFormat('EEEE, d/M/yyyy', 'id_ID');

String formatRupiah(num value) =>
    _rupiah.format(value).replaceFirst('Rp', 'Rp ');

String formatDecimal(num value) => _decimal.format(value);

String formatCompactRupiah(num value) {
  final absolute = value.abs();
  final sign = value < 0 ? '-' : '';
  if (absolute >= 1000000000) {
    return '$sign${(absolute / 1000000000).toStringAsFixed(1)} M';
  }
  if (absolute >= 1000000) {
    return '$sign${(absolute / 1000000).toStringAsFixed(1)} jt';
  }
  if (absolute >= 1000) {
    return '$sign${(absolute / 1000).toStringAsFixed(0)} rb';
  }
  return '$sign${absolute.toStringAsFixed(0)}';
}

String formatDate(DateTime value) => _date.format(value);

String formatDayHeader(DateTime value) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final date = DateTime(value.year, value.month, value.day);
  if (date == today) return 'Hari ini';
  if (date == today.subtract(const Duration(days: 1))) return 'Kemarin';
  return _dayHeader.format(value);
}

String formatMonth(DateTime value) => _month.format(value);

String formatShortMonth(DateTime value) => _shortMonth.format(value);

String formatDayMonth(DateTime value) => _dayMonth.format(value);

String formatWeekday(DateTime value) => _weekday.format(value);

String formatTransactionDate(DateTime value) => _transactionDate.format(value);

double parseMoney(String input) {
  final normalized = input.replaceAll(RegExp(r'[^0-9]'), '');
  return double.tryParse(normalized) ?? 0;
}
