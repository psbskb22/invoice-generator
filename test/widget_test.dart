import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:invoice_generator/core/error/failures.dart';
import 'package:invoice_generator/features/auth/domain/entities/user_entity.dart';
import 'package:invoice_generator/features/auth/presentation/pages/login_page.dart';
import 'package:just_di/just_di.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import 'features/auth/presentation/controller/auth_controller_test.dart'
    show MockAuthRepository, buildController;

void main() {
  late MockAuthRepository repository;

  setUp(() {
    repository = MockAuthRepository();
    JustDi.registerSingleton(buildController(repository));
  });

  tearDown(() => JustDi.reset());

  Future<void> pumpLoginPage(WidgetTester tester) {
    return tester.pumpWidget(const MaterialApp(home: LoginPage()));
  }

  Future<void> signIn(WidgetTester tester) async {
    await tester.enterText(
      find.byType(TextFormField).at(0),
      'test@example.com',
    );
    await tester.enterText(find.byType(TextFormField).at(1), 'secret123');
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
  }

  testWidgets('offers Google sign-in only where it is available', (
    tester,
  ) async {
    await pumpLoginPage(tester);
    expect(find.text('Continue with Google'), findsOneWidget);

    JustDi.reset();
    JustDi.registerSingleton(
      buildController(repository, googleSignInAvailable: false),
    );
    await tester.pumpWidget(const SizedBox());
    await pumpLoginPage(tester);
    expect(find.text('Continue with Google'), findsNothing);
  });

  testWidgets('shows a spinner while signing in', (tester) async {
    final response = Completer<Either<Failure, UserEntity>>();
    when(
      () => repository.signInWithEmailAndPassword(
        email: any(named: 'email'),
        password: any(named: 'password'),
      ),
    ).thenAnswer((_) => response.future);

    await pumpLoginPage(tester);
    await signIn(tester);
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    response.complete(const Left(AuthFailure('nope')));
    await tester.pumpAndSettle();
  });

  testWidgets('shows the error message when sign-in fails', (tester) async {
    when(
      () => repository.signInWithEmailAndPassword(
        email: any(named: 'email'),
        password: any(named: 'password'),
      ),
    ).thenAnswer(
      (_) async => const Left(AuthFailure('Incorrect email or password.')),
    );

    await pumpLoginPage(tester);
    await signIn(tester);
    await tester.pumpAndSettle();

    expect(find.text('Incorrect email or password.'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });
}
