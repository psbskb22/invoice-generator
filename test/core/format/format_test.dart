import 'package:flutter_test/flutter_test.dart';
import 'package:invoice_generator/core/format/amount_in_words.dart';
import 'package:invoice_generator/core/format/money.dart';
import 'package:invoice_generator/core/gst/financial_year.dart';

void main() {
  group('Money', () {
    test('formats with Indian digit grouping', () {
      expect(Money.format(12345678), '₹1,23,456.78');
      expect(Money.format(0), '₹0.00');
      expect(Money.plain(123456789012), '1,23,45,67,890.12');
    });

    test('parses what people type', () {
      expect(Money.parse('1,234.50'), 123450);
      expect(Money.parse('₹ 99.9'), 9990);
      expect(Money.parse('1234'), 123400);
      expect(Money.parse('.5'), 50);
      expect(Money.parse('-10'), -1000);
    });

    test('rejects text that is not an amount', () {
      expect(Money.parse(''), isNull);
      expect(Money.parse('abc'), isNull);
      expect(Money.parse('1.234'), isNull);
      expect(Money.parse('1.2.3'), isNull);
    });

    test('compact amounts use thousands, lakh and crore', () {
      expect(Money.compact(95000), '₹950');
      expect(Money.compact(4500000), '₹45K');
      expect(Money.compact(12000000), '₹1.2L');
      expect(Money.compact(10000000), '₹1L');
      expect(Money.compact(3400000000), '₹3.4Cr');
      expect(Money.compact(-250000), '-₹2.5K');
    });

    test('editable text drops grouping and trailing zeros', () {
      expect(Money.editable(123450), '1234.5');
      expect(Money.editable(123400), '1234');
      expect(Money.editable(5), '0.05');
      expect(Money.parse(Money.editable(987654)), 987654);
    });
  });

  group('AmountInWords', () {
    test('uses lakh and crore', () {
      expect(
        AmountInWords.rupees(12030500),
        'Rupees One Lakh Twenty Thousand Three Hundred Five Only',
      );
      expect(
        AmountInWords.number(123456789),
        'Twelve Crore Thirty Four Lakh Fifty Six Thousand Seven Hundred Eighty Nine',
      );
    });

    test('adds paise and handles zero', () {
      expect(AmountInWords.rupees(1050), 'Rupees Ten and Fifty Paise Only');
      expect(AmountInWords.rupees(0), 'Rupees Zero Only');
      expect(
        AmountInWords.rupees(99),
        'Rupees Zero and Ninety Nine Paise Only',
      );
    });

    test('handles round numbers', () {
      expect(AmountInWords.number(100000), 'One Lakh');
      expect(AmountInWords.number(10000000), 'One Crore');
      expect(AmountInWords.number(1000000000), 'One Hundred Crore');
    });
  });

  group('FinancialYear', () {
    test('runs April to March', () {
      expect(FinancialYear.of(DateTime(2026, 4, 1)), '2026-27');
      expect(FinancialYear.of(DateTime(2027, 3, 31)), '2026-27');
      expect(FinancialYear.of(DateTime(2027, 4, 1)), '2027-28');
      expect(FinancialYear.of(DateTime(2000, 1, 15)), '1999-00');
    });

    test('gives the first and last day', () {
      expect(FinancialYear.range('2026-27'), (
        DateTime.utc(2026, 4, 1),
        DateTime.utc(2027, 3, 31),
      ));
    });
  });
}
