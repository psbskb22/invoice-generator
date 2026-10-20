import 'package:equatable/equatable.dart';
import '../../domain/entities/company_entity.dart';

sealed class CompanyState extends Equatable {
  const CompanyState();

  @override
  List<Object?> get props => [];
}

final class CompanyInitial extends CompanyState {
  const CompanyInitial();
}

final class CompanyLoading extends CompanyState {
  const CompanyLoading();
}

final class CompanyLoaded extends CompanyState {
  final CompanyEntity? company;

  const CompanyLoaded(this.company);

  @override
  List<Object?> get props => [company];
}

final class CompanyError extends CompanyState {
  final String message;

  const CompanyError(this.message);

  @override
  List<Object> get props => [message];
}

final class LogoUploading extends CompanyState {
  const LogoUploading();
}

final class LogoUploaded extends CompanyState {
  final String logoUrl;

  const LogoUploaded(this.logoUrl);

  @override
  List<Object> get props => [logoUrl];
}

final class CompanyOperationSuccess extends CompanyState {
  final String message;

  const CompanyOperationSuccess(this.message);

  @override
  List<Object> get props => [message];
}
