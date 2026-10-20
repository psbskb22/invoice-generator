import 'package:flutter/foundation.dart';
import 'package:just_signals/just_signals.dart';
import '../../domain/entities/company_entity.dart';
import '../../domain/usecases/create_company.dart';
import '../../domain/usecases/get_company.dart';
import '../../domain/usecases/update_company.dart';
import '../../domain/usecases/upload_logo.dart';
import 'company_state.dart';

/// Runs the company use cases and exposes the result as a reactive [state].
class CompanyController {
  final CreateCompany _createCompany;
  final UpdateCompany _updateCompany;
  final GetCompany _getCompany;
  final UploadLogo _uploadLogo;

  CompanyController({
    required this._createCompany,
    required this._updateCompany,
    required this._getCompany,
    required this._uploadLogo,
  });

  final Signal<CompanyState> state = Signal(
    const CompanyInitial(),
    debugLabel: 'company.state',
  );

  Future<void> loadCompany(String userId) async {
    state.value = const CompanyLoading();

    final result = await _getCompany(GetCompanyParams(userId));

    state.value = result.fold(
      (failure) => CompanyError(failure.message),
      (company) => CompanyLoaded(company),
    );
  }

  Future<void> createCompany(CompanyEntity company) async {
    state.value = const CompanyLoading();

    final result = await _createCompany(CreateCompanyParams(company));

    state.value = result.fold(
      (failure) => CompanyError(failure.message),
      (company) => CompanyLoaded(company),
    );
  }

  Future<void> updateCompany(CompanyEntity company) async {
    state.value = const CompanyLoading();

    final result = await _updateCompany(UpdateCompanyParams(company));

    state.value = result.fold(
      (failure) => CompanyError(failure.message),
      (company) => CompanyLoaded(company),
    );
  }

  Future<void> uploadLogo(Uint8List bytes, String fileName) async {
    state.value = const LogoUploading();

    final result = await _uploadLogo(UploadLogoParams(bytes, fileName));

    state.value = result.fold(
      (failure) => CompanyError(failure.message),
      (logoUrl) => LogoUploaded(logoUrl),
    );
  }

  void dispose() => state.dispose();
}
