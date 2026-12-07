import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:invoice_generator/app/shell/app_destination.dart';
import 'package:invoice_generator/app/shell/app_shell.dart';
import 'package:invoice_generator/app/theme.dart';
import 'package:just_di/just_di.dart';
import 'package:material_ui/material_ui.dart';

import '../features/auth/presentation/controller/auth_controller_test.dart'
    show MockAuthRepository, buildController;

void main() {
  setUp(() => JustDi.registerSingleton(buildController(MockAuthRepository())));
  tearDown(() => JustDi.reset());

  Future<GoRouter> pumpShell(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final router = GoRouter(
      initialLocation: '/invoices',
      routes: [
        ShellRoute(
          builder: (context, state, child) =>
              AppShell(location: state.uri.path, child: child),
          routes: [
            for (final destination in AppDestination.values)
              GoRoute(
                path: destination.path,
                builder: (_, _) => Text('${destination.label} page'),
                routes: [
                  GoRoute(path: ':id', builder: (_, _) => const Text('detail')),
                ],
              ),
          ],
        ),
      ],
    );
    await tester.pumpWidget(
      MaterialApp.router(theme: AppTheme.light(), routerConfig: router),
    );
    await tester.pumpAndSettle();
    return router;
  }

  testWidgets('phones get a bottom bar with a More sheet', (tester) async {
    await pumpShell(tester, const Size(400, 800));

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);

    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reports'));
    await tester.pumpAndSettle();
    expect(find.text('Reports page'), findsOneWidget);
  });

  testWidgets('tablets get a rail that fits a short window', (tester) async {
    await pumpShell(tester, const Size(1000, 600));

    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('desktop gets a sidebar with every section', (tester) async {
    await pumpShell(tester, const Size(1440, 900));

    expect(find.byType(NavigationDrawer), findsOneWidget);
    for (final destination in AppDestination.values) {
      expect(find.text(destination.label), findsWidgets);
    }

    await tester.tap(find.text('Credit notes'));
    await tester.pumpAndSettle();
    expect(find.text('Credit notes page'), findsOneWidget);
  });

  testWidgets('Ctrl+N opens a new invoice', (tester) async {
    final router = await pumpShell(tester, const Size(1440, 900));

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyN);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();

    expect(
      router.routerDelegate.currentConfiguration.uri.path,
      '/invoices/new',
    );
  });

  test('every location maps to its section', () {
    expect(AppDestination.forLocation('/invoices/42'), AppDestination.invoices);
    expect(
      AppDestination.forLocation('/credit-notes'),
      AppDestination.creditNotes,
    );
    expect(AppDestination.forLocation('/invoicesx'), isNull);
  });
}
