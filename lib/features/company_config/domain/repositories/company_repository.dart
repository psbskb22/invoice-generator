import 'package:dartz/dartz.dart';
import 'package:flutter/foundation.dart';
import '../../../../core/error/failures.dart';
import '../entities/company_entity.dart';

abstract class CompanyRepository {
  Future<Either<Failure, CompanyEntity>> createCompany(CompanyEntity company);
  Future<Either<Failure, CompanyEntity>> updateCompany(CompanyEntity company);
  Future<Either<Failure, CompanyEntity?>> getCompany(String userId);
  Future<Either<Failure, void>> deleteCompany(String companyId);
  Future<Either<Failure, String>> uploadLogo(Uint8List bytes, String fileName);
}
