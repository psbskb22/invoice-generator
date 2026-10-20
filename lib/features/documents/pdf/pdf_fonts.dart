import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// Noto Sans, bundled so PDFs print ₹ and accented names the same on every
/// platform, offline. (The PDF standard fonts have no ₹.) The bundled files
/// keep the Latin, punctuation and currency ranges of the full font.
class PdfFonts {
  PdfFonts._(this.regular, this.bold);

  final pw.Font regular;
  final pw.Font bold;

  static Future<PdfFonts>? _loading;

  /// Loads the fonts once; later calls reuse them.
  static Future<PdfFonts> load() =>
      _loading ??= _load().catchError((Object error) {
        _loading = null;
        throw error;
      });

  static Future<PdfFonts> _load() async {
    final regular = await rootBundle.load('assets/fonts/NotoSans-Regular.ttf');
    final bold = await rootBundle.load('assets/fonts/NotoSans-Bold.ttf');
    return PdfFonts._(pw.Font.ttf(regular), pw.Font.ttf(bold));
  }

  /// A theme that never falls back to the standard fonts, not even for
  /// italics.
  pw.ThemeData theme({required double fontSize, required PdfColor ink}) {
    final theme = pw.ThemeData.withFont(
      base: regular,
      bold: bold,
      italic: regular,
      boldItalic: bold,
    );
    return theme.copyWith(
      defaultTextStyle: theme.defaultTextStyle.copyWith(
        fontSize: fontSize,
        color: ink,
        lineSpacing: 1,
      ),
    );
  }
}
