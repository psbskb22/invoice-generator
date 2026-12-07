import 'package:material_ui/material_ui.dart';

/// The top-level sections of the app, in sidebar order.
enum AppDestination {
  dashboard(
    '/dashboard',
    'Dashboard',
    Icons.space_dashboard_outlined,
    Icons.space_dashboard,
    group: 'Overview',
  ),
  invoices(
    '/invoices',
    'Invoices',
    Icons.receipt_long_outlined,
    Icons.receipt_long,
    group: 'Sales',
  ),
  quotes(
    '/quotes',
    'Quotes',
    Icons.request_quote_outlined,
    Icons.request_quote,
    group: 'Sales',
  ),
  creditNotes(
    '/credit-notes',
    'Credit notes',
    Icons.assignment_return_outlined,
    Icons.assignment_return,
    group: 'Sales',
  ),
  recurring(
    '/recurring',
    'Recurring',
    Icons.event_repeat_outlined,
    Icons.event_repeat,
    group: 'Sales',
  ),
  payments(
    '/payments',
    'Payments',
    Icons.payments_outlined,
    Icons.payments,
    group: 'Money',
  ),
  customers(
    '/customers',
    'Customers',
    Icons.people_outline,
    Icons.people,
    group: 'Directory',
  ),
  items(
    '/items',
    'Items',
    Icons.inventory_2_outlined,
    Icons.inventory_2,
    group: 'Directory',
  ),
  reports(
    '/reports',
    'Reports',
    Icons.bar_chart_outlined,
    Icons.bar_chart,
    group: 'Insights',
  ),
  settings('/settings', 'Settings', Icons.settings_outlined, Icons.settings);

  const AppDestination(
    this.path,
    this.label,
    this.icon,
    this.selectedIcon, {
    this.group,
  });

  final String path;
  final String label;
  final IconData icon;
  final IconData selectedIcon;

  /// Sidebar heading this section sits under; `null` for the footer.
  final String? group;

  /// Sections in the phone bottom bar; the rest are under "More".
  static const compactBar = [dashboard, invoices, payments, customers];

  /// Sections in the tablet rail; the rest are under "More".
  static const rail = [
    dashboard,
    invoices,
    quotes,
    payments,
    customers,
    items,
    reports,
  ];

  /// The section that owns [location], e.g. `/invoices/42` → [invoices].
  static AppDestination? forLocation(String location) {
    for (final destination in values) {
      if (location == destination.path ||
          location.startsWith('${destination.path}/')) {
        return destination;
      }
    }
    return null;
  }
}
