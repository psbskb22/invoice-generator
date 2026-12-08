import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:just_di/just_di.dart';
import 'package:just_signals/just_signals.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/layout/window_size.dart';
import '../../features/auth/presentation/controller/auth_controller.dart';
import '../../features/auth/presentation/controller/auth_state.dart';
import '../widgets/app_logo.dart';
import 'app_destination.dart';
import 'sync_status_indicator.dart';

/// Frame around every signed-in screen: a bottom bar on phones, a rail on
/// tablets and small windows, a sidebar on desktop.
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.location, required this.child});

  /// The current route path, used to highlight its section.
  final String location;
  final Widget child;

  static const newInvoicePath = '/invoices/new';

  static final _documentPath = RegExp(
    r'^/(invoices|quotes|credit-notes)/([^/]+)$',
  );

  /// The PDF page for the document open at [location], if any.
  static String? pdfPathFor(String location) {
    final match = _documentPath.firstMatch(location);
    if (match == null || match[2] == 'new') return null;
    return '$location/pdf';
  }

  @override
  Widget build(BuildContext context) {
    final current = AppDestination.forLocation(location);
    final shell = switch (WindowSize.of(context)) {
      WindowSize.compact => _CompactShell(current: current, child: child),
      WindowSize.medium ||
      WindowSize.expanded => _RailShell(current: current, child: child),
      WindowSize.large => _SidebarShell(current: current, child: child),
    };

    void newInvoice() => context.go(newInvoicePath);
    // On an open document, Ctrl+P shows its PDF (where Ctrl+P prints).
    final pdf = pdfPathFor(location);
    void showPdf() {
      if (pdf != null) context.go(pdf);
    }

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyN, control: true):
            newInvoice,
        const SingleActivator(LogicalKeyboardKey.keyN, meta: true): newInvoice,
        const SingleActivator(LogicalKeyboardKey.keyP, control: true): showPdf,
        const SingleActivator(LogicalKeyboardKey.keyP, meta: true): showPdf,
      },
      child: Focus(autofocus: true, child: shell),
    );
  }
}

class _CompactShell extends StatelessWidget {
  const _CompactShell({required this.current, required this.child});

  final AppDestination? current;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    const shown = AppDestination.compactBar;
    final theme = Theme.of(context);
    return Scaffold(
      body: child,
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(color: theme.colorScheme.outlineVariant),
          ),
        ),
        child: NavigationBar(
          selectedIndex: _selectedIndex(current, shown) ?? 0,
          onDestinationSelected: (index) => index < shown.length
              ? context.go(shown[index].path)
              : _showMore(context, shown),
          destinations: [
            for (final destination in shown)
              NavigationDestination(
                icon: Icon(destination.icon),
                selectedIcon: Icon(destination.selectedIcon),
                label: destination.label,
              ),
            const NavigationDestination(icon: Icon(Icons.menu), label: 'More'),
          ],
        ),
      ),
    );
  }
}

class _RailShell extends StatelessWidget {
  const _RailShell({required this.current, required this.child});

  final AppDestination? current;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    const shown = AppDestination.rail;
    final rail = NavigationRail(
      selectedIndex: _selectedIndex(current, shown),
      labelType: NavigationRailLabelType.all,
      groupAlignment: -1,
      leading: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: FloatingActionButton(
          elevation: 0,
          tooltip: 'New invoice',
          onPressed: () => context.go(AppShell.newInvoicePath),
          child: const Icon(Icons.add),
        ),
      ),
      onDestinationSelected: (index) => index < shown.length
          ? context.go(shown[index].path)
          : _showMore(context, shown),
      destinations: [
        for (final destination in shown)
          NavigationRailDestination(
            icon: Icon(destination.icon),
            selectedIcon: Icon(destination.selectedIcon),
            label: Text(destination.label),
          ),
        const NavigationRailDestination(
          icon: Icon(Icons.menu),
          label: Text('More'),
        ),
      ],
    );

    return Scaffold(
      body: Row(
        children: [
          // Scrolls when the window is too short for every destination.
          LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: IntrinsicHeight(child: rail),
              ),
            ),
          ),
          const VerticalDivider(width: 1),
          Expanded(child: child),
        ],
      ),
    );
  }
}

class _SidebarShell extends StatelessWidget {
  const _SidebarShell({required this.current, required this.child});

  final AppDestination? current;
  final Widget child;

  static const width = 280.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const destinations = AppDestination.values;

    final children = <Widget>[
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 16, 16),
        child: Row(
          children: [
            const AppLogo(size: 36),
            const SizedBox(width: 12),
            Flexible(
              child: Text(
                'Invoice Generator',
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: FilledButton.icon(
          onPressed: () => context.go(AppShell.newInvoicePath),
          icon: const Icon(Icons.add),
          label: const Text('New invoice'),
        ),
      ),
    ];
    String? group;
    for (final destination in destinations) {
      if (destination.group != group) {
        group = destination.group;
        children.add(
          group == null
              ? const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 28, vertical: 8),
                  child: Divider(),
                )
              : Padding(
                  padding: const EdgeInsets.fromLTRB(28, 16, 16, 6),
                  child: Text(
                    group.toUpperCase(),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
        );
      }
      children.add(
        NavigationDrawerDestination(
          icon: Icon(destination.icon),
          selectedIcon: Icon(destination.selectedIcon),
          label: Text(destination.label),
        ),
      );
    }

    return Scaffold(
      body: Row(
        children: [
          // The account stays pinned below the scrolling sections.
          SizedBox(
            width: width,
            // Material, not a ColoredBox, so the account tiles' ink shows.
            child: Material(
              color:
                  theme.navigationDrawerTheme.backgroundColor ??
                  theme.colorScheme.surfaceContainerLow,
              child: Column(
                children: [
                  Expanded(
                    child: NavigationDrawer(
                      // Rebuilt per section: the drawer's indicator could
                      // otherwise stay on the previous destination.
                      key: ValueKey(current),
                      selectedIndex: current == null
                          ? null
                          : destinations.indexOf(current!),
                      onDestinationSelected: (index) =>
                          context.go(destinations[index].path),
                      children: children,
                    ),
                  ),
                  const Divider(),
                  const Padding(
                    padding: EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: SyncStatusIndicator(),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.only(bottom: 8),
                    child: _AccountTile(),
                  ),
                ],
              ),
            ),
          ),
          const VerticalDivider(width: 1),
          Expanded(child: child),
        ],
      ),
    );
  }
}

/// The signed-in account, with a sign-out button.
class _AccountTile extends StatelessWidget {
  const _AccountTile();

  @override
  Widget build(BuildContext context) {
    final auth = JustDi.get<AuthController>();
    return SignalBuilder<AuthState>(
      signal: auth.state,
      builder: (context, state, _) {
        final user = state is Authenticated ? state.user : null;
        return ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 28),
          leading: const Icon(Icons.account_circle_outlined),
          title: Text(
            user?.displayName?.isNotEmpty == true
                ? user!.displayName!
                : 'Signed in',
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: user == null
              ? null
              : Text(user.email, overflow: TextOverflow.ellipsis),
          trailing: IconButton(
            tooltip: 'Sign out',
            icon: const Icon(Icons.logout),
            onPressed: auth.signOut,
          ),
        );
      },
    );
  }
}

/// Index of [current] among [shown]; the "More" entry when it is elsewhere.
int? _selectedIndex(AppDestination? current, List<AppDestination> shown) {
  if (current == null) return null;
  final index = shown.indexOf(current);
  return index >= 0 ? index : shown.length;
}

/// The sections that did not fit in the bar or rail, plus the account.
Future<void> _showMore(BuildContext context, List<AppDestination> shown) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        children: [
          for (final destination in AppDestination.values)
            if (!shown.contains(destination))
              ListTile(
                leading: Icon(destination.icon),
                title: Text(destination.label),
                onTap: () {
                  Navigator.pop(sheetContext);
                  context.go(destination.path);
                },
              ),
          const Divider(),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Align(
              alignment: Alignment.centerLeft,
              child: SyncStatusIndicator(),
            ),
          ),
          const _AccountTile(),
        ],
      ),
    ),
  );
}
