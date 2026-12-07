import 'package:material_ui/material_ui.dart';

import '../../core/layout/window_size.dart';

/// A list and the selected record's detail: side by side when the window is
/// wide enough, otherwise the detail alone once something is selected.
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

  /// Whether the list and detail appear together at this size.
  static bool isSplit(BuildContext context) =>
      WindowSize.of(context).showsListAndDetail;

  @override
  Widget build(BuildContext context) {
    final size = WindowSize.of(context);
    if (!size.showsListAndDetail) return detail ?? list;

    return Row(
      children: [
        SizedBox(width: size == WindowSize.large ? 420 : 340, child: list),
        const VerticalDivider(width: 1),
        Expanded(child: detail ?? emptyDetail ?? const SizedBox.shrink()),
      ],
    );
  }
}
