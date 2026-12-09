import 'package:flutter/services.dart';

const _monthNames = <String>[
  'Januari',
  'Februari',
  'Maret',
  'April',
  'Mei',
  'Juni',
  'Juli',
  'Agustus',
  'September',
  'Oktober',
  'November',
  'Desember',
];
const _shortMonthNames = <String>[
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'Mei',
  'Jun',
  'Jul',
  'Agu',
  'Sep',
  'Okt',
  'Nov',
  'Des',
];
const _weekdayNames = <String>[
  'Senin',
  'Selasa',
  'Rabu',
  'Kamis',
  'Jumat',
  'Sabtu',
  'Minggu',
];

String formatRupiah(num value) => 'Rp ${_groupThousands(value)}';

String formatDecimal(num value) => _groupThousands(value);

String _groupThousands(num value) {
  final rounded = value.round();
  final digits = rounded.abs().toString();
  final firstGroupLength = digits.length % 3;
  final buffer = StringBuffer();
  if (rounded < 0) buffer.write('-');
  var index = 0;
  var wroteGroup = false;
  if (firstGroupLength != 0) {
    buffer.write(digits.substring(0, firstGroupLength));
    index = firstGroupLength;
    wroteGroup = true;
  }
  while (index < digits.length) {
    if (wroteGroup) buffer.write('.');
    buffer.write(digits.substring(index, index + 3));
    index += 3;
    wroteGroup = true;
  }
  return buffer.toString();
}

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

String formatDate(DateTime value) =>
    '${value.day} ${_shortMonthNames[value.month - 1]} ${value.year}';

String formatDayHeader(DateTime value) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final date = DateTime(value.year, value.month, value.day);
  if (date == today) return 'Hari ini';
  if (date == today.subtract(const Duration(days: 1))) return 'Kemarin';
  return '${formatWeekday(value)}, ${formatDate(value)}';
}

String formatMonth(DateTime value) =>
    '${_monthNames[value.month - 1]} ${value.year}';

String formatShortMonth(DateTime value) => _shortMonthNames[value.month - 1];

String formatDayMonth(DateTime value) =>
    '${value.day.toString().padLeft(2, '0')}/'
    '${value.month.toString().padLeft(2, '0')}';

String formatWeekday(DateTime value) => _weekdayNames[value.weekday - 1];

String formatTransactionDate(DateTime value) =>
    '${formatWeekday(value)}, ${value.day}/${value.month}/${value.year}';

double parseMoney(String input) {
  final normalized = input.replaceAll(RegExp(r'[^0-9]'), '');
  return double.tryParse(normalized) ?? 0;
}

String formatDecimalFraction(num value, {int maximumFractionDigits = 3}) {
  var result = value.toStringAsFixed(maximumFractionDigits);
  result = result.replaceFirst(RegExp(r'0+$'), '');
  result = result.replaceFirst(RegExp(r'\.$'), '');
  return result.replaceAll('.', ',');
}

double parseDecimalFraction(String input) {
  final normalized = input.trim().replaceAll(',', '.');
  return double.tryParse(normalized) ?? 0;
}

class ThousandsSeparatorInputFormatter extends TextInputFormatter {
  const ThousandsSeparatorInputFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    var digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) digits = '0';
    digits = digits.replaceFirst(RegExp(r'^0+(?=\d)'), '');
    final value = int.tryParse(digits);
    if (value == null) return oldValue;
    final formatted = formatDecimal(value);
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

class DecimalFractionInputFormatter extends TextInputFormatter {
  const DecimalFractionInputFormatter({this.maximumFractionDigits = 3});

  final int maximumFractionDigits;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    var text = newValue.text.replaceAll('.', ',');
    text = text.replaceAll(RegExp(r'[^0-9,]'), '');
    if (text.isEmpty) return newValue.copyWith(text: '');
    if (','.allMatches(text).length > 1) return oldValue;

    final parts = text.split(',');
    var whole = parts.first.replaceFirst(RegExp(r'^0+(?=\d)'), '');
    if (whole.isEmpty) whole = '0';
    final hasSeparator = text.contains(',');
    final fraction = parts.length == 1
        ? ''
        : parts[1].substring(
            0,
            parts[1].length.clamp(0, maximumFractionDigits),
          );
    final formatted = hasSeparator ? '$whole,$fraction' : whole;
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}
