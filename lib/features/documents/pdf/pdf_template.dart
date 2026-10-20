/// The PDF layouts a business can choose from. All carry the fields a GST
/// tax invoice must show; they differ in look and density.
enum PdfTemplate {
  classic(
    'Classic',
    'Boxed, traditional layout',
    defaultAccent: 0xFF1E3A8A,
    fontSize: 9,
  ),
  modern(
    'Modern',
    'Clean, with a coloured header',
    defaultAccent: 0xFF4F46E5,
    fontSize: 9,
  ),
  compact(
    'Compact',
    'Smaller type, more lines per page',
    defaultAccent: 0xFF0F766E,
    fontSize: 8,
  );

  const PdfTemplate(
    this.label,
    this.description, {
    required this.defaultAccent,
    required this.fontSize,
  });

  final String label;
  final String description;

  /// ARGB colour used when the business has not picked one.
  final int defaultAccent;

  /// Body text size in points.
  final double fontSize;

  /// The template saved as [id], falling back to [classic].
  static PdfTemplate byId(String? id) {
    for (final template in values) {
      if (template.name == id) return template;
    }
    return classic;
  }

  /// Accent colours offered in settings: ARGB and name. Each template's
  /// default is among them.
  static const accents = {
    0xFF4F46E5: 'Indigo',
    0xFF1E3A8A: 'Navy',
    0xFF0F766E: 'Teal',
    0xFF047857: 'Green',
    0xFFB91C1C: 'Red',
    0xFF9F1239: 'Rose',
    0xFFC2410C: 'Orange',
    0xFF7E22CE: 'Purple',
    0xFF334155: 'Slate',
  };
}
