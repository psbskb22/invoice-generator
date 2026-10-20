import 'package:equatable/equatable.dart';
import '../../domain/entities/company_entity.dart';

abstract class CompanyState extends Equatable {
  const CompanyState();

  @override
  List<Object?> get props => [];
}

class CompanyInitial extends CompanyState {
  const CompanyInitial();
}

class CompanyLoading extends CompanyState {
  const CompanyLoading();
}

class CompanyLoaded extends CompanyState {
  final CompanyEntity? company;

  const CompanyLoaded(this.company);

  @override
  List<Object?> get props => [company];
}

class CompanyError extends CompanyState {
  final String message;

  const CompanyError(this.message);

  @override
  List<Object> get props => [message];
}

class LogoUploading extends CompanyState {
  const LogoUploading();
}

class LogoUploaded extends CompanyState {
  final String logoUrl;

  const LogoUploaded(this.logoUrl);

  @override
  List<Object> get props => [logoUrl];
}

class CompanyOperationSuccess extends CompanyState {
  final String message;

  const CompanyOperationSuccess(this.message);

  @override
  List<Object> get props => [message];
}
