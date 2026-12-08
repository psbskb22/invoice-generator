import 'package:material_ui/material_ui.dart';

import '../../core/layout/window_size.dart';

/// A list and the selected record's detail: side by side when the window is
/// wide enough, otherwise the detail alone once something is selected.
///
/// The list's rows are inset 8 px from its edges (its ListView adds the
/// other 8), so a selected row's rounded highlight does not touch them.
class ListDetailLayout extends StatelessWidget {
  const ListDetailLayout({
    super.key,
    required this.list,
    this.detail,
    this.emptyDetail,
  });

  final Widget list;

  /// The selected record, or `null` when nothing is selected.
  final Widget? detail;

  /// Shown beside the list when nothing is selected.
  final Widget? emptyDetail;

  /// Padding for the list's ListView.
  static const listPadding = EdgeInsets.fromLTRB(8, 0, 8, 8);

  /// Whether the list and detail appear together at this size.
  static bool isSplit(BuildContext context) =>
      WindowSize.of(context).showsListAndDetail;

  @override
  Widget build(BuildContext context) {
    final size = WindowSize.of(context);
    final theme = Theme.of(context);
    // The selected row: a soft rounded highlight, as in the sidebar.
    final rows = ListTileTheme.merge(
      contentPadding: const EdgeInsets.symmetric(horizontal: 8),
      selectedTileColor: theme.colorScheme.secondaryContainer,
      selectedColor: theme.colorScheme.onSecondaryContainer,
      child: list,
    );
    if (!size.showsListAndDetail) return detail ?? rows;

    // Beside the detail, the list sits on the cards' raised colour, like
    // the sidebar, and the detail on the page.
    final pane = theme.cardTheme.color ?? theme.colorScheme.surface;
    return Row(
      children: [
        SizedBox(
          width: size == WindowSize.large ? 420 : 340,
          child: Theme(
            data: theme.copyWith(
              scaffoldBackgroundColor: pane,
              appBarTheme: theme.appBarTheme.copyWith(backgroundColor: pane),
            ),
            child: rows,
          ),
        ),
        const VerticalDivider(width: 1),
        Expanded(child: detail ?? emptyDetail ?? const SizedBox.shrink()),
      ],
    );
  }
}
