import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../repositories/company_repository.dart';

class UploadLogo implements UseCase<String, UploadLogoParams> {
  final CompanyRepository repository;

  UploadLogo(this.repository);

  @override
  Future<Either<Failure, String>> call(UploadLogoParams params) async {
    return await repository.uploadLogo(params.filePath);
  }
}

class UploadLogoParams extends Equatable {
  final String filePath;

  const UploadLogoParams(this.filePath);

  @override
  List<Object> get props => [filePath];
}
