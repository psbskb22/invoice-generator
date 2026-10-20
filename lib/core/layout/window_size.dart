import 'package:flutter/widgets.dart';

/// Material 3 window size classes, by available width.
///
/// - [compact]: phones in portrait (< 600)
/// - [medium]: large phones in landscape, small tablets (600–839)
/// - [expanded]: tablets, small desktop windows (840–1199)
/// - [large]: desktop and landscape tablets (≥ 1200)
enum WindowSize {
  compact,
  medium,
  expanded,
  large;

  static WindowSize fromWidth(double width) {
    if (width < 600) return compact;
    if (width < 840) return medium;
    if (width < 1200) return expanded;
    return large;
  }

  static WindowSize of(BuildContext context) =>
      fromWidth(MediaQuery.sizeOf(context).width);

  bool get isCompact => this == compact;

  /// Wide enough to show a list and its detail side by side.
  bool get showsListAndDetail => index >= expanded.index;
}
