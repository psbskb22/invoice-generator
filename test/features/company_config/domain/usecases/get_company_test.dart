import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:dartz/dartz.dart';
import 'package:invoice_generator/core/error/failures.dart';
import 'package:invoice_generator/features/company_config/domain/entities/company_entity.dart';
import 'package:invoice_generator/features/company_config/domain/repositories/company_repository.dart';
import 'package:invoice_generator/features/company_config/domain/usecases/get_company.dart';

class MockCompanyRepository extends Mock implements CompanyRepository {}

void main() {
  late GetCompany usecase;
  late MockCompanyRepository mockCompanyRepository;

  setUp(() {
    mockCompanyRepository = MockCompanyRepository();
    usecase = GetCompany(mockCompanyRepository);
  });

  const testUserId = 'user123';
  final testCompany = CompanyEntity(
    id: 'company123',
    userId: testUserId,
    name: 'Test Company',
    gstNumber: '12ABCDE1234F1Z5',
    address: '123 Test St',
    city: 'Test City',
    state: 'Test State',
    pincode: '123456',
    country: 'India',
    createdAt: DateTime.now(),
    updatedAt: DateTime.now(),
  );

  test('should get company for user', () async {
    // arrange
    when(
      () => mockCompanyRepository.getCompany(any()),
    ).thenAnswer((_) async => Right(testCompany));

    // act
    final result = await usecase(const GetCompanyParams(testUserId));

    // assert
    expect(result, Right(testCompany));
    verify(() => mockCompanyRepository.getCompany(testUserId)).called(1);
    verifyNoMoreInteractions(mockCompanyRepository);
  });

  test('should return null when company not found', () async {
    // arrange
    when(
      () => mockCompanyRepository.getCompany(any()),
    ).thenAnswer((_) async => const Right(null));

    // act
    final result = await usecase(const GetCompanyParams(testUserId));

    // assert
    expect(result, const Right(null));
    verify(() => mockCompanyRepository.getCompany(testUserId)).called(1);
  });

  test('should return failure when getting company fails', () async {
    // arrange
    const testFailure = ServerFailure('Failed to get company');
    when(
      () => mockCompanyRepository.getCompany(any()),
    ).thenAnswer((_) async => const Left(testFailure));

    // act
    final result = await usecase(const GetCompanyParams(testUserId));

    // assert
    expect(result, const Left(testFailure));
    verify(() => mockCompanyRepository.getCompany(testUserId)).called(1);
  });
}
