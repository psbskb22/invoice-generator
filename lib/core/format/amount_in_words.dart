/// Rupee amounts in words, in the Indian system (thousand, lakh, crore), as
/// printed on invoices: "Rupees One Lakh Five Thousand and Fifty Paise Only".
abstract final class AmountInWords {
  static const _ones = [
    '',
    'One',
    'Two',
    'Three',
    'Four',
    'Five',
    'Six',
    'Seven',
    'Eight',
    'Nine',
    'Ten',
    'Eleven',
    'Twelve',
    'Thirteen',
    'Fourteen',
    'Fifteen',
    'Sixteen',
    'Seventeen',
    'Eighteen',
    'Nineteen',
  ];
  static const _tens = [
    '',
    '',
    'Twenty',
    'Thirty',
    'Forty',
    'Fifty',
    'Sixty',
    'Seventy',
    'Eighty',
    'Ninety',
  ];

  static String rupees(int paise) {
    final whole = paise.abs() ~/ 100;
    final fraction = paise.abs() % 100;
    final parts = [
      'Rupees ${whole == 0 ? 'Zero' : number(whole)}',
      if (fraction > 0) 'and ${number(fraction)} Paise',
      'Only',
    ];
    return (paise < 0 ? 'Minus ' : '') + parts.join(' ');
  }

  /// [value] in words using crore / lakh / thousand / hundred.
  static String number(int value) {
    if (value == 0) return 'Zero';
    final words = <String>[];
    var rest = value;
    for (final (size, name) in const [
      (10000000, 'Crore'),
      (100000, 'Lakh'),
      (1000, 'Thousand'),
      (100, 'Hundred'),
    ]) {
      final count = rest ~/ size;
      if (count > 0) {
        // Above 99 crore, the crore count itself is spelled in this system.
        words.add(
          '${count < 100 ? _belowHundred(count) : number(count)} $name',
        );
        rest %= size;
      }
    }
    if (rest > 0) words.add(_belowHundred(rest));
    return words.join(' ');
  }

  static String _belowHundred(int value) {
    if (value < 20) return _ones[value];
    final unit = value % 10;
    return unit == 0
        ? _tens[value ~/ 10]
        : '${_tens[value ~/ 10]} ${_ones[unit]}';
  }
}
