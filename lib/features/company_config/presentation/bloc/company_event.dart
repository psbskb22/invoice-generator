import 'package:equatable/equatable.dart';
import '../../domain/entities/company_entity.dart';

abstract class CompanyEvent extends Equatable {
  const CompanyEvent();

  @override
  List<Object?> get props => [];
}

class LoadCompany extends CompanyEvent {
  final String userId;

  const LoadCompany(this.userId);

  @override
  List<Object> get props => [userId];
}

class CreateCompanyEvent extends CompanyEvent {
  final CompanyEntity company;

  const CreateCompanyEvent(this.company);

  @override
  List<Object> get props => [company];
}

class UpdateCompanyEvent extends CompanyEvent {
  final CompanyEntity company;

  const UpdateCompanyEvent(this.company);

  @override
  List<Object> get props => [company];
}

class UploadLogoEvent extends CompanyEvent {
  final String filePath;

  const UploadLogoEvent(this.filePath);

  @override
  List<Object> get props => [filePath];
}

class DeleteCompanyEvent extends CompanyEvent {
  final String companyId;

  const DeleteCompanyEvent(this.companyId);

  @override
  List<Object> get props => [companyId];
}
