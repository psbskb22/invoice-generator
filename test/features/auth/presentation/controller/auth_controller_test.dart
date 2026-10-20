import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:invoice_generator/core/error/failures.dart';
import 'package:invoice_generator/features/auth/domain/entities/user_entity.dart';
import 'package:invoice_generator/features/auth/domain/repositories/auth_repository.dart';
import 'package:invoice_generator/features/auth/domain/usecases/get_current_user.dart';
import 'package:invoice_generator/features/auth/domain/usecases/reset_password.dart';
import 'package:invoice_generator/features/auth/domain/usecases/sign_in_with_email_and_password.dart';
import 'package:invoice_generator/features/auth/domain/usecases/sign_in_with_google.dart';
import 'package:invoice_generator/features/auth/domain/usecases/sign_out.dart';
import 'package:invoice_generator/features/auth/domain/usecases/sign_up_with_email_and_password.dart';
import 'package:invoice_generator/features/auth/presentation/controller/auth_controller.dart';
import 'package:invoice_generator/features/auth/presentation/controller/auth_state.dart';
import 'package:mocktail/mocktail.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

AuthController buildController(
  AuthRepository repository, {
  bool googleSignInAvailable = true,
}) {
  return AuthController(
    signInWithEmailAndPassword: SignInWithEmailAndPassword(repository),
    signUpWithEmailAndPassword: SignUpWithEmailAndPassword(repository),
    signInWithGoogle: SignInWithGoogle(repository),
    signOut: SignOut(repository),
    getCurrentUser: GetCurrentUser(repository),
    resetPassword: ResetPassword(repository),
    googleSignInAvailable: googleSignInAvailable,
  );
}

void main() {
  late MockAuthRepository repository;
  late AuthController controller;
  late List<AuthState> states;

  final testUser = UserEntity(
    id: '123',
    email: 'test@example.com',
    displayName: 'Test User',
    createdAt: DateTime(2026, 1, 1),
  );

  setUp(() {
    repository = MockAuthRepository();
    controller = buildController(repository);
    states = [];
    controller.state.addListener(() => states.add(controller.state.value));
  });

  tearDown(() => controller.dispose());

  test('starts in AuthInitial', () {
    expect(controller.state.value, const AuthInitial());
  });

  group('checkAuthStatus', () {
    test('is Authenticated when a user is signed in', () async {
      when(() => repository.getCurrentUser())
          .thenAnswer((_) async => Right(testUser));

      await controller.checkAuthStatus();

      expect(states, [const AuthLoading(), Authenticated(testUser)]);
    });

    test('is Unauthenticated when nobody is signed in', () async {
      when(() => repository.getCurrentUser())
          .thenAnswer((_) async => const Right(null));

      await controller.checkAuthStatus();

      expect(controller.state.value, const Unauthenticated());
    });

    test('is Unauthenticated when the lookup fails', () async {
      when(() => repository.getCurrentUser())
          .thenAnswer((_) async => const Left(CacheFailure('boom')));

      await controller.checkAuthStatus();

      expect(controller.state.value, const Unauthenticated());
    });
  });

  group('signInWithEmail', () {
    test('goes through AuthLoading to Authenticated', () async {
      when(
        () => repository.signInWithEmailAndPassword(
          email: 'test@example.com',
          password: 'secret',
        ),
      ).thenAnswer((_) async => Right(testUser));

      await controller.signInWithEmail(
        email: 'test@example.com',
        password: 'secret',
      );

      expect(states, [const AuthLoading(), Authenticated(testUser)]);
    });

    test('reports the failure message as AuthError', () async {
      when(
        () => repository.signInWithEmailAndPassword(
          email: any(named: 'email'),
          password: any(named: 'password'),
        ),
      ).thenAnswer(
        (_) async => const Left(AuthFailure('Incorrect email or password.')),
      );

      await controller.signInWithEmail(email: 'a@b.c', password: 'x');

      expect(
        controller.state.value,
        const AuthError('Incorrect email or password.'),
      );
    });
  });

  test('signUpWithEmail passes the display name through', () async {
    when(
      () => repository.signUpWithEmailAndPassword(
        email: 'test@example.com',
        password: 'secret',
        displayName: 'Test User',
      ),
    ).thenAnswer((_) async => Right(testUser));

    await controller.signUpWithEmail(
      email: 'test@example.com',
      password: 'secret',
      displayName: 'Test User',
    );

    expect(controller.state.value, Authenticated(testUser));
  });

  test('signInWithGoogle ends Authenticated', () async {
    when(() => repository.signInWithGoogle())
        .thenAnswer((_) async => Right(testUser));

    await controller.signInWithGoogle();

    expect(controller.state.value, Authenticated(testUser));
  });

  group('signOut', () {
    test('ends Unauthenticated', () async {
      when(() => repository.signOut())
          .thenAnswer((_) async => const Right(null));

      await controller.signOut();

      expect(states, [const AuthLoading(), const Unauthenticated()]);
    });

    test('reports a failure as AuthError', () async {
      when(() => repository.signOut())
          .thenAnswer((_) async => const Left(AuthFailure('Sign out failed')));

      await controller.signOut();

      expect(controller.state.value, const AuthError('Sign out failed'));
    });
  });
}
