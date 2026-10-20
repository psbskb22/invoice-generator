/// GST rates offered when adding items and lines, in basis points.
///
/// The defaults follow the slabs in force since 22 September 2025: 0, 0.25,
/// 3, 5, 18 and 40 per cent. The older 12% and 28% slabs stay selectable for
/// documents dated before the change.
abstract final class GstRates {
  static const current = [0, 25, 300, 500, 1800, 4000];
  static const legacy = [1200, 2800];
  static const all = [0, 25, 300, 500, 1200, 1800, 2800, 4000];

  /// `18%`, `0.25%`.
  static String label(int basisPoints) {
    final whole = basisPoints ~/ 100;
    final rest = basisPoints % 100;
    if (rest == 0) return '$whole%';
    return '$whole.${rest.toString().padLeft(2, '0').replaceAll(RegExp(r'0$'), '')}%';
  }
}

/// GST unit quantity codes (UQC) offered for items and lines.
abstract final class Units {
  static const common = {
    'NOS': 'Numbers',
    'PCS': 'Pieces',
    'KGS': 'Kilograms',
    'GMS': 'Grams',
    'LTR': 'Litres',
    'MTR': 'Metres',
    'SQM': 'Square metres',
    'BOX': 'Boxes',
    'PAC': 'Packs',
    'SET': 'Sets',
    'DOZ': 'Dozens',
    'OTH': 'Others',
  };
}
