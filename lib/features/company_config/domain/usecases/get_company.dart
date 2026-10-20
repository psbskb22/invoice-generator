import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/company_entity.dart';
import '../repositories/company_repository.dart';

class GetCompany implements UseCase<CompanyEntity?, GetCompanyParams> {
  final CompanyRepository repository;

  GetCompany(this.repository);

  @override
  Future<Either<Failure, CompanyEntity?>> call(GetCompanyParams params) async {
    return await repository.getCompany(params.userId);
  }
}

class GetCompanyParams extends Equatable {
  final String userId;

  const GetCompanyParams(this.userId);

  @override
  List<Object> get props => [userId];
}
