import 'package:dompet_bulanan/core/formatters.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const formatter = ThousandsSeparatorInputFormatter();

  test('pemisah ribuan ditambahkan saat nominal diketik', () {
    final result = formatter.formatEditUpdate(
      const TextEditingValue(text: '0'),
      const TextEditingValue(text: '1000000'),
    );

    expect(result.text, '1.000.000');
    expect(result.selection.baseOffset, result.text.length);
  });

  test('nol awal dihapus dan kolom kosong kembali menjadi nol', () {
    final withLeadingZero = formatter.formatEditUpdate(
      const TextEditingValue(text: '0'),
      const TextEditingValue(text: '01000'),
    );
    final empty = formatter.formatEditUpdate(
      withLeadingZero,
      TextEditingValue.empty,
    );

    expect(withLeadingZero.text, '1.000');
    expect(empty.text, '0');
  });

  test('format rupiah ringan tetap membulatkan dan memisahkan ribuan', () {
    expect(formatRupiah(1234567), 'Rp 1.234.567');
    expect(formatRupiah(-1250.6), 'Rp -1.251');
    expect(formatDecimal(0), '0');
  });

  test('format dan parse pecahan gram memakai koma Indonesia', () {
    expect(formatDecimalFraction(2), '2');
    expect(formatDecimalFraction(2.5), '2,5');
    expect(formatDecimalFraction(0.125), '0,125');
    expect(parseDecimalFraction('2,75'), 2.75);
  });
}
