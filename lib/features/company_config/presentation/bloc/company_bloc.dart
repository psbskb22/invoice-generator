import 'package:flutter_bloc/flutter_bloc.dart';
import '../../domain/usecases/create_company.dart';
import '../../domain/usecases/get_company.dart';
import '../../domain/usecases/update_company.dart';
import '../../domain/usecases/upload_logo.dart';
import 'company_event.dart';
import 'company_state.dart';

class CompanyBloc extends Bloc<CompanyEvent, CompanyState> {
  final CreateCompany createCompany;
  final UpdateCompany updateCompany;
  final GetCompany getCompany;
  final UploadLogo uploadLogo;

  CompanyBloc({
    required this.createCompany,
    required this.updateCompany,
    required this.getCompany,
    required this.uploadLogo,
  }) : super(const CompanyInitial()) {
    on<LoadCompany>(_onLoadCompany);
    on<CreateCompanyEvent>(_onCreateCompany);
    on<UpdateCompanyEvent>(_onUpdateCompany);
    on<UploadLogoEvent>(_onUploadLogo);
  }

  Future<void> _onLoadCompany(
    LoadCompany event,
    Emitter<CompanyState> emit,
  ) async {
    emit(const CompanyLoading());

    final result = await getCompany(GetCompanyParams(event.userId));

    result.fold(
      (failure) => emit(CompanyError(failure.message)),
      (company) => emit(CompanyLoaded(company)),
    );
  }

  Future<void> _onCreateCompany(
    CreateCompanyEvent event,
    Emitter<CompanyState> emit,
  ) async {
    emit(const CompanyLoading());

    final result = await createCompany(CreateCompanyParams(event.company));

    result.fold(
      (failure) => emit(CompanyError(failure.message)),
      (company) => emit(CompanyLoaded(company)),
    );
  }

  Future<void> _onUpdateCompany(
    UpdateCompanyEvent event,
    Emitter<CompanyState> emit,
  ) async {
    emit(const CompanyLoading());

    final result = await updateCompany(UpdateCompanyParams(event.company));

    result.fold(
      (failure) => emit(CompanyError(failure.message)),
      (company) => emit(CompanyLoaded(company)),
    );
  }

  Future<void> _onUploadLogo(
    UploadLogoEvent event,
    Emitter<CompanyState> emit,
  ) async {
    emit(const LogoUploading());

    final result = await uploadLogo(UploadLogoParams(event.filePath));

    result.fold(
      (failure) => emit(CompanyError(failure.message)),
      (logoUrl) => emit(LogoUploaded(logoUrl)),
    );
  }
}
