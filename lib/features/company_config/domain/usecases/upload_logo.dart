import 'package:dartz/dartz.dart';
import 'package:flutter/foundation.dart';
import 'package:equatable/equatable.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../repositories/company_repository.dart';

class UploadLogo implements UseCase<String, UploadLogoParams> {
  final CompanyRepository repository;

  UploadLogo(this.repository);

  @override
  Future<Either<Failure, String>> call(UploadLogoParams params) async {
    return await repository.uploadLogo(params.bytes, params.fileName);
  }
}

class UploadLogoParams extends Equatable {
  final Uint8List bytes;
  final String fileName;

  const UploadLogoParams(this.bytes, this.fileName);

  @override
  List<Object> get props => [bytes, fileName];
}
