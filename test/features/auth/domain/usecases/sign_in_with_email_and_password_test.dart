import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:dartz/dartz.dart';
import 'package:invoice_generator/core/error/failures.dart';
import 'package:invoice_generator/features/auth/domain/entities/user_entity.dart';
import 'package:invoice_generator/features/auth/domain/repositories/auth_repository.dart';
import 'package:invoice_generator/features/auth/domain/usecases/sign_in_with_email_and_password.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

void main() {
  late SignInWithEmailAndPassword usecase;
  late MockAuthRepository mockAuthRepository;

  setUp(() {
    mockAuthRepository = MockAuthRepository();
    usecase = SignInWithEmailAndPassword(mockAuthRepository);
  });

  const testEmail = 'test@example.com';
  const testPassword = 'password123';
  final testUser = UserEntity(
    id: '123',
    email: testEmail,
    displayName: 'Test User',
    photoUrl: null,
    createdAt: DateTime.now(),
  );

  test('should sign in user with email and password', () async {
    // arrange
    when(
      () => mockAuthRepository.signInWithEmailAndPassword(
        email: any(named: 'email'),
        password: any(named: 'password'),
      ),
    ).thenAnswer((_) async => Right(testUser));

    // act
    final result = await usecase(
      const SignInParams(email: testEmail, password: testPassword),
    );

    // assert
    expect(result, Right(testUser));
    verify(
      () => mockAuthRepository.signInWithEmailAndPassword(
        email: testEmail,
        password: testPassword,
      ),
    ).called(1);
    verifyNoMoreInteractions(mockAuthRepository);
  });

  test('should return failure when sign in fails', () async {
    // arrange
    const testFailure = AuthFailure('Invalid credentials');
    when(
      () => mockAuthRepository.signInWithEmailAndPassword(
        email: any(named: 'email'),
        password: any(named: 'password'),
      ),
    ).thenAnswer((_) async => const Left(testFailure));

    // act
    final result = await usecase(
      const SignInParams(email: testEmail, password: testPassword),
    );

    // assert
    expect(result, const Left(testFailure));
    verify(
      () => mockAuthRepository.signInWithEmailAndPassword(
        email: testEmail,
        password: testPassword,
      ),
    ).called(1);
  });
}
