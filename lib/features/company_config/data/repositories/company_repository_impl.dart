import 'package:dartz/dartz.dart';
import 'package:flutter/foundation.dart';
import '../../../../core/error/exceptions.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/network/network_info.dart';
import '../../domain/entities/company_entity.dart';
import '../../domain/repositories/company_repository.dart';
import '../datasources/company_local_data_source.dart';
import '../datasources/company_remote_data_source.dart';
import '../models/company_model.dart';

class CompanyRepositoryImpl implements CompanyRepository {
  final CompanyRemoteDataSource remoteDataSource;
  final CompanyLocalDataSource localDataSource;
  final NetworkInfo networkInfo;

  CompanyRepositoryImpl({
    required this.remoteDataSource,
    required this.localDataSource,
    required this.networkInfo,
  });

  @override
  Future<Either<Failure, CompanyEntity>> createCompany(
    CompanyEntity company,
  ) async {
    if (!await networkInfo.isConnected) {
      return const Left(NetworkFailure('No internet connection'));
    }

    try {
      final companyModel = CompanyModel.fromEntity(company);
      final result = await remoteDataSource.createCompany(companyModel);
      await localDataSource.cacheCompany(result);
      return Right(result);
    } on ServerException catch (e) {
      return Left(ServerFailure(e.message));
    } catch (e) {
      return Left(ServerFailure('An unexpected error occurred'));
    }
  }

  @override
  Future<Either<Failure, CompanyEntity>> updateCompany(
    CompanyEntity company,
  ) async {
    if (!await networkInfo.isConnected) {
      return const Left(NetworkFailure('No internet connection'));
    }

    try {
      final companyModel = CompanyModel.fromEntity(company);
      final result = await remoteDataSource.updateCompany(companyModel);
      await localDataSource.cacheCompany(result);
      return Right(result);
    } on ServerException catch (e) {
      return Left(ServerFailure(e.message));
    } catch (e) {
      return Left(ServerFailure('An unexpected error occurred'));
    }
  }

  @override
  Future<Either<Failure, CompanyEntity?>> getCompany(String userId) async {
    try {
      // Try remote first if connected
      if (await networkInfo.isConnected) {
        try {
          final remoteCompany = await remoteDataSource.getCompany(userId);
          if (remoteCompany != null) {
            await localDataSource.cacheCompany(remoteCompany);
            return Right(remoteCompany);
          }
        } catch (e) {
          // If remote fails, try cache
        }
      }

      // Fall back to cache
      final cachedCompany = await localDataSource.getCachedCompany();
      return Right(cachedCompany);
    } on ServerException catch (e) {
      return Left(ServerFailure(e.message));
    } on CacheException catch (e) {
      return Left(CacheFailure(e.message));
    } catch (e) {
      return Left(ServerFailure('An unexpected error occurred'));
    }
  }

  @override
  Future<Either<Failure, void>> deleteCompany(String companyId) async {
    if (!await networkInfo.isConnected) {
      return const Left(NetworkFailure('No internet connection'));
    }

    try {
      await remoteDataSource.deleteCompany(companyId);
      await localDataSource.clearCachedCompany();
      return const Right(null);
    } on ServerException catch (e) {
      return Left(ServerFailure(e.message));
    } catch (e) {
      return Left(ServerFailure('An unexpected error occurred'));
    }
  }

  @override
  Future<Either<Failure, String>> uploadLogo(
    Uint8List bytes,
    String fileName,
  ) async {
    if (!await networkInfo.isConnected) {
      return const Left(NetworkFailure('No internet connection'));
    }

    try {
      final logoUrl = await remoteDataSource.uploadLogo(bytes, fileName);
      return Right(logoUrl);
    } on StorageException catch (e) {
      return Left(StorageFailure(e.message));
    } catch (e) {
      return Left(StorageFailure('An unexpected error occurred'));
    }
  }
}
