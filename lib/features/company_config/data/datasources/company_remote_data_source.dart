import 'package:flutter/foundation.dart';
import 'package:just_firebase/just_firebase.dart';
import '../../../../core/error/exceptions.dart';
import '../models/company_model.dart';

abstract class CompanyRemoteDataSource {
  Future<CompanyModel> createCompany(CompanyModel company);
  Future<CompanyModel> updateCompany(CompanyModel company);
  Future<CompanyModel?> getCompany(String userId);
  Future<void> deleteCompany(String companyId);
  Future<String> uploadLogo(Uint8List bytes, String fileName);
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
  Future<String> uploadLogo(Uint8List bytes, String fileName) async {
    // Bytes rather than a path, so this also works on the web.
    final path =
        'company_logos/${DateTime.now().millisecondsSinceEpoch}_$fileName';

    return switch (await storage.uploadBytes(
      path,
      bytes,
      contentType: _imageContentType(fileName),
    )) {
      StorageSuccess(:final value) => value.downloadUrl,
      StorageFailure(:final error) =>
        throw StorageException('Failed to upload logo: ${error.message}'),
    };
  }

  static String? _imageContentType(String fileName) {
    final extension = fileName.split('.').last.toLowerCase();
    return switch (extension) {
      'png' => 'image/png',
      'jpg' || 'jpeg' => 'image/jpeg',
      'webp' => 'image/webp',
      'gif' => 'image/gif',
      _ => null,
    };
  }
}
