import 'package:material_ui/material_ui.dart';

/// Light and dark themes; the app follows the system setting.
///
/// Indigo keeps the brand colour clear of the status colours below, so
/// paid, pending and overdue stay easy to tell apart at a glance.
abstract final class AppTheme {
  static const seed = Color(0xFF4F46E5);

  static ThemeData light() => _build(Brightness.light);

  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final scheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: brightness,
      // Keeps the primary close to the seed instead of a muted tone.
      dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
    );
    return ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
      visualDensity: VisualDensity.adaptivePlatformDensity,
      extensions: [StatusColors.of(brightness)],
      inputDecorationTheme: const InputDecorationTheme(
        border: OutlineInputBorder(),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      dividerTheme: DividerThemeData(color: scheme.outlineVariant, space: 1),
      // The sidebar is a permanent NavigationDrawer: square, flat.
      drawerTheme: const DrawerThemeData(
        shape: RoundedRectangleBorder(),
        elevation: 0,
      ),
      navigationDrawerTheme: NavigationDrawerThemeData(
        tileHeight: 48,
        backgroundColor: scheme.surfaceContainerLow,
      ),
    );
  }
}

/// Colours for document and payment states, tuned per brightness.
@immutable
class StatusColors extends ThemeExtension<StatusColors> {
  const StatusColors({
    required this.paid,
    required this.pending,
    required this.overdue,
    required this.draft,
  });

  final Color paid;
  final Color pending;
  final Color overdue;
  final Color draft;

  static StatusColors of(Brightness brightness) =>
      brightness == Brightness.light
      ? const StatusColors(
          paid: Color(0xFF15803D),
          pending: Color(0xFFB45309),
          overdue: Color(0xFFB91C1C),
          draft: Color(0xFF64748B),
        )
      : const StatusColors(
          paid: Color(0xFF4ADE80),
          pending: Color(0xFFFBBF24),
          overdue: Color(0xFFF87171),
          draft: Color(0xFF94A3B8),
        );

  @override
  StatusColors copyWith({
    Color? paid,
    Color? pending,
    Color? overdue,
    Color? draft,
  }) {
    return StatusColors(
      paid: paid ?? this.paid,
      pending: pending ?? this.pending,
      overdue: overdue ?? this.overdue,
      draft: draft ?? this.draft,
    );
  }

  @override
  StatusColors lerp(StatusColors? other, double t) {
    if (other == null) return this;
    return StatusColors(
      paid: Color.lerp(paid, other.paid, t)!,
      pending: Color.lerp(pending, other.pending, t)!,
      overdue: Color.lerp(overdue, other.overdue, t)!,
      draft: Color.lerp(draft, other.draft, t)!,
    );
  }
}
