import 'package:just_firebase/just_firebase.dart';
import '../../../../core/error/exceptions.dart';
import '../models/company_model.dart';

abstract class CompanyRemoteDataSource {
  Future<CompanyModel> createCompany(CompanyModel company);
  Future<CompanyModel> updateCompany(CompanyModel company);
  Future<CompanyModel?> getCompany(String userId);
  Future<void> deleteCompany(String companyId);
  Future<String> uploadLogo(String filePath);
}

class CompanyRemoteDataSourceImpl implements CompanyRemoteDataSource {
  final JustFirestore firestore;
  final JustFirebaseStorage storage;

  CompanyRemoteDataSourceImpl({required this.firestore, required this.storage});

  @override
  Future<CompanyModel> createCompany(CompanyModel company) async {
    final error = await firestore.setDocument(
      'companies/${company.id}',
      company.toJson(),
    );
    if (error != null) {
      throw ServerException('Failed to create company: ${error.message}');
    }
    return company;
  }

  @override
  Future<CompanyModel> updateCompany(CompanyModel company) async {
    final error = await firestore.updateDocument(
      'companies/${company.id}',
      company.toJson(),
    );
    if (error != null) {
      throw ServerException('Failed to update company: ${error.message}');
    }
    return company;
  }

  @override
  Future<CompanyModel?> getCompany(String userId) async {
    final result = await firestore.getCollection(
      'companies',
      query: JustFirestoreQuery(
        filters: [JustFirestoreFilter('userId', FilterOperator.isEqualTo, userId)],
        limit: 1,
      ),
    );

    return switch (result) {
      FirestoreSuccess(value: []) => null,
      FirestoreSuccess(:final value) => CompanyModel.fromJson(value.first.data),
      FirestoreFailure(:final error) =>
        throw ServerException('Failed to get company: ${error.message}'),
    };
  }

  @override
  Future<void> deleteCompany(String companyId) async {
    final error = await firestore.deleteDocument('companies/$companyId');
    if (error != null) {
      throw ServerException('Failed to delete company: ${error.message}');
    }
  }

  @override
  Future<String> uploadLogo(String filePath) async {
    final fileName =
        '${DateTime.now().millisecondsSinceEpoch}_${Uri.file(filePath).pathSegments.last}';

    return switch (await storage.uploadFile('company_logos/$fileName', filePath)) {
      StorageSuccess(:final value) => value.downloadUrl,
      StorageFailure(:final error) =>
        throw StorageException('Failed to upload logo: ${error.message}'),
    };
  }
}
