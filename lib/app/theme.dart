import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:material_ui/material_ui.dart';

/// Light and dark themes; the app follows the system setting.
///
/// Indigo is the brand colour, as in the app icon, and stays clear of the
/// status colours below, so paid, pending and overdue are easy to tell apart.
/// Surfaces are cool neutrals in tiers: cards and navigation sit one step
/// above the page, so sections stand apart without heavy colour, and
/// selection is a light wash of the brand colour.
abstract final class AppTheme {
  /// The brand colour, as in the app icon.
  static const seed = Color(0xFF4F46E5);

  /// The page colour in light mode. The launch screens and the web page use
  /// it too (as #F6F7FB), so the app opens without a flash.
  static const lightBackground = Color(0xFFF6F7FB);

  /// The page colour in dark mode (#0F1218 on the launch screens).
  static const darkBackground = Color(0xFF0F1218);

  static ThemeData light() => _build(Brightness.light);

  static ThemeData dark() => _build(Brightness.dark);

  /// The colour scheme for [brightness]: brand tones and neutral surfaces
  /// set by hand, the remaining roles derived from [seed].
  static ColorScheme colorScheme(Brightness brightness) {
    final light = brightness == Brightness.light;
    Color pick(int lightValue, int darkValue) =>
        Color(light ? lightValue : darkValue);
    return ColorScheme.fromSeed(
      seedColor: seed,
      brightness: brightness,
      dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
      // In dark mode, light enough for links, strong enough that filled
      // buttons still read as indigo, not pale lavender.
      primary: pick(0xFF4F46E5, 0xFF818CF8),
      onPrimary: pick(0xFFFFFFFF, 0xFF1E1B4B),
      primaryContainer: pick(0xFFE0E7FF, 0xFF3730A3),
      onPrimaryContainer: pick(0xFF312E81, 0xFFE0E7FF),
      secondary: pick(0xFF5B6478, 0xFFB3B9CC),
      onSecondary: pick(0xFFFFFFFF, 0xFF252A38),
      // Selection: navigation, chips and tonal buttons.
      secondaryContainer: pick(0xFFE6E8FC, 0xFF2C3060),
      onSecondaryContainer: pick(0xFF2E2A8F, 0xFFDDE1FF),
      surface: light ? lightBackground : darkBackground,
      onSurface: pick(0xFF161B26, 0xFFE4E7EE),
      onSurfaceVariant: pick(0xFF586174, 0xFF9AA2B3),
      surfaceDim: pick(0xFFD8DCE5, 0xFF0F1218),
      surfaceBright: pick(0xFFFFFFFF, 0xFF343A47),
      surfaceContainerLowest: pick(0xFFFFFFFF, 0xFF0A0C10),
      surfaceContainerLow: pick(0xFFF1F3F8, 0xFF161A22),
      surfaceContainer: pick(0xFFECEFF5, 0xFF1B1F28),
      surfaceContainerHigh: pick(0xFFE6E9F0, 0xFF232833),
      surfaceContainerHighest: pick(0xFFE0E4EC, 0xFF2C313D),
      outline: pick(0xFF8A93A6, 0xFF6B7385),
      outlineVariant: pick(0xFFE2E6ED, 0xFF282D39),
      inverseSurface: pick(0xFF1F2430, 0xFFE4E7EE),
      onInverseSurface: pick(0xFFF1F3F8, 0xFF1B1F28),
      inversePrimary: pick(0xFFA5B4FC, 0xFF4F46E5),
    );
  }

  static ThemeData _build(Brightness brightness) {
    final light = brightness == Brightness.light;
    final scheme = colorScheme(brightness);
    final text = _textTheme(scheme);

    // Cards and navigation: white on the grey page in light mode, a step
    // lighter than the page in dark mode.
    final raised = light
        ? scheme.surfaceContainerLowest
        : scheme.surfaceContainerLow;
    // Dialogs, sheets and menus float above the cards.
    final overlay = light
        ? scheme.surfaceContainerLowest
        : scheme.surfaceContainerHigh;
    // The border of a control that also has a label, softer than [outline].
    final controlBorder = Color(light ? 0xFFD3D8E2 : 0xFF3A4050);
    final menuLabel = text.labelLarge?.copyWith(fontWeight: FontWeight.w500);

    const radius = BorderRadius.all(Radius.circular(10));
    const controlShape = RoundedRectangleBorder(borderRadius: radius);

    Color selectedOr(Set<WidgetState> states, Color selected, Color other) =>
        states.contains(WidgetState.selected) ? selected : other;

    return ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
      visualDensity: VisualDensity.adaptivePlatformDensity,
      textTheme: text,
      scaffoldBackgroundColor: scheme.surface,
      // Dropdown menus and other popups.
      canvasColor: overlay,
      extensions: [StatusColors.of(brightness)],
      appBarTheme: AppBarThemeData(
        // Flat on the page; a shade darker once content scrolls under it.
        backgroundColor: WidgetStateColor.resolveWith(
          (states) => states.contains(WidgetState.scrolledUnder)
              ? scheme.surfaceContainer
              : scheme.surface,
        ),
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: raised,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      dividerTheme: DividerThemeData(color: scheme.outlineVariant, space: 1),
      inputDecorationTheme: InputDecorationThemeData(
        // A light outline at rest that darkens on hover and turns primary
        // when focused, so a form of fields reads as calm, not boxed in.
        border: WidgetStateInputBorder.resolveWith((states) {
          final focused = states.contains(WidgetState.focused);
          final color = states.contains(WidgetState.disabled)
              ? scheme.onSurface.withValues(alpha: 0.12)
              : states.contains(WidgetState.error)
              ? scheme.error
              : focused
              ? scheme.primary
              : states.contains(WidgetState.hovered)
              ? scheme.outline
              : controlBorder;
          return OutlineInputBorder(
            borderRadius: radius,
            borderSide: BorderSide(color: color, width: focused ? 2 : 1),
          );
        }),
      ),
      // Flat switches: a grey track when off and the brand colour when on,
      // without Material's outline.
      switchTheme: SwitchThemeData(
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? null
              : selectedOr(
                  states,
                  scheme.primary,
                  scheme.surfaceContainerHighest,
                ),
        ),
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? null
              : selectedOr(states, scheme.onPrimary, scheme.outline),
        ),
      ),
      // Rounded hover and press highlights. ListDetailLayout adds the
      // selected rows' colour to its own lists.
      listTileTheme: const ListTileThemeData(
        shape: RoundedRectangleBorder(borderRadius: radius),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(shape: controlShape),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          shape: controlShape,
          side: BorderSide(color: controlBorder),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(shape: controlShape),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(shape: controlShape),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          shape: controlShape,
          side: BorderSide(color: controlBorder),
          selectedBackgroundColor: scheme.secondaryContainer,
          selectedForegroundColor: scheme.onSecondaryContainer,
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        elevation: 2,
        focusElevation: 2,
        hoverElevation: 4,
        highlightElevation: 2,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(14)),
        ),
      ),
      chipTheme: ChipThemeData(
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(8)),
        ),
        // Selected chips are filled; the rest are outlined.
        side: WidgetStateBorderSide.resolveWith(
          (states) => BorderSide(
            color: selectedOr(states, Colors.transparent, controlBorder),
          ),
        ),
        selectedColor: scheme.secondaryContainer,
        showCheckmark: false,
        labelStyle: text.labelLarge?.copyWith(
          fontWeight: FontWeight.w500,
          color: WidgetStateColor.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? scheme.onSurface.withValues(alpha: 0.38)
                : selectedOr(
                    states,
                    scheme.onSecondaryContainer,
                    scheme.onSurfaceVariant,
                  ),
          ),
        ),
      ),
      // The sidebar is a permanent NavigationDrawer: square, flat.
      drawerTheme: const DrawerThemeData(
        shape: RoundedRectangleBorder(),
        elevation: 0,
      ),
      navigationDrawerTheme: NavigationDrawerThemeData(
        backgroundColor: raised,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        tileHeight: 44,
        indicatorColor: scheme.secondaryContainer,
        indicatorShape: controlShape,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => text.labelLarge?.copyWith(
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w600
                : FontWeight.w500,
            color: selectedOr(
              states,
              scheme.onSecondaryContainer,
              scheme.onSurfaceVariant,
            ),
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            size: 22,
            color: selectedOr(
              states,
              scheme.onSecondaryContainer,
              scheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: raised,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        height: 72,
        indicatorColor: scheme.secondaryContainer,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => text.labelMedium?.copyWith(
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w600
                : FontWeight.w500,
            color: selectedOr(
              states,
              scheme.onSurface,
              scheme.onSurfaceVariant,
            ),
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: selectedOr(
              states,
              scheme.onSecondaryContainer,
              scheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: raised,
        indicatorColor: scheme.secondaryContainer,
        selectedIconTheme: IconThemeData(color: scheme.onSecondaryContainer),
        unselectedIconTheme: IconThemeData(color: scheme.onSurfaceVariant),
        selectedLabelTextStyle: text.labelMedium?.copyWith(
          fontWeight: FontWeight.w600,
          color: scheme.onSurface,
        ),
        unselectedLabelTextStyle: text.labelMedium?.copyWith(
          fontWeight: FontWeight.w500,
          color: scheme.onSurfaceVariant,
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: overlay,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(16)),
        ),
        titleTextStyle: text.titleLarge,
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: overlay,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(16)),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: overlay,
        modalBackgroundColor: overlay,
        surfaceTintColor: Colors.transparent,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: overlay,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: scheme.outlineVariant),
        ),
        // Menu items at the usual label weight, lighter than buttons.
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => menuLabel?.copyWith(
            color: states.contains(WidgetState.disabled)
                ? scheme.onSurface.withValues(alpha: 0.38)
                : scheme.onSurface,
          ),
        ),
      ),
      menuButtonTheme: MenuButtonThemeData(
        style: MenuItemButton.styleFrom(textStyle: menuLabel),
      ),
      menuTheme: MenuThemeData(
        style: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(overlay),
          surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: radius,
              side: BorderSide(color: scheme.outlineVariant),
            ),
          ),
        ),
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: controlShape,
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: scheme.inverseSurface,
          borderRadius: const BorderRadius.all(Radius.circular(6)),
        ),
        textStyle: text.bodySmall?.copyWith(color: scheme.onInverseSurface),
      ),
    );
  }

  /// The Material type scale with firmer headings: headlines and the large
  /// and small titles semi-bold, so pages and cards read in a clear order.
  /// The medium title keeps its weight: dropdowns show their value in it.
  static TextTheme _textTheme(ColorScheme scheme) {
    final typography = Typography.material2021(
      platform: defaultTargetPlatform,
      colorScheme: scheme,
    );
    // Sizes first, then the platform's font and colours, as Theme does.
    final base = typography.englishLike
        .merge(
          scheme.brightness == Brightness.light
              ? typography.black
              : typography.white,
        )
        .apply(bodyColor: scheme.onSurface, displayColor: scheme.onSurface);
    TextStyle? semiBold(TextStyle? style) =>
        style?.copyWith(fontWeight: FontWeight.w600);
    return base.copyWith(
      headlineLarge: semiBold(base.headlineLarge),
      headlineMedium: semiBold(base.headlineMedium),
      headlineSmall: semiBold(base.headlineSmall),
      titleLarge: semiBold(base.titleLarge),
      titleSmall: semiBold(base.titleSmall),
      labelLarge: semiBold(base.labelLarge),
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
