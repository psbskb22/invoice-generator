import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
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
  final FirebaseFirestore firestore;
  final FirebaseStorage storage;

  CompanyRemoteDataSourceImpl({required this.firestore, required this.storage});

  @override
  Future<CompanyModel> createCompany(CompanyModel company) async {
    try {
      await firestore
          .collection('companies')
          .doc(company.id)
          .set(company.toJson());
      return company;
    } catch (e) {
      throw ServerException('Failed to create company: ${e.toString()}');
    }
  }

  @override
  Future<CompanyModel> updateCompany(CompanyModel company) async {
    try {
      await firestore
          .collection('companies')
          .doc(company.id)
          .update(company.toJson());
      return company;
    } catch (e) {
      throw ServerException('Failed to update company: ${e.toString()}');
    }
  }

  @override
  Future<CompanyModel?> getCompany(String userId) async {
    try {
      final querySnapshot = await firestore
          .collection('companies')
          .where('userId', isEqualTo: userId)
          .limit(1)
          .get();

      if (querySnapshot.docs.isEmpty) {
        return null;
      }

      return CompanyModel.fromJson(querySnapshot.docs.first.data());
    } catch (e) {
      throw ServerException('Failed to get company: ${e.toString()}');
    }
  }

  @override
  Future<void> deleteCompany(String companyId) async {
    try {
      await firestore.collection('companies').doc(companyId).delete();
    } catch (e) {
      throw ServerException('Failed to delete company: ${e.toString()}');
    }
  }

  @override
  Future<String> uploadLogo(String filePath) async {
    try {
      final file = File(filePath);
      final fileName =
          '${DateTime.now().millisecondsSinceEpoch}_${file.uri.pathSegments.last}';
      final ref = storage.ref().child('company_logos/$fileName');

      final uploadTask = await ref.putFile(file);
      final downloadUrl = await uploadTask.ref.getDownloadURL();

      return downloadUrl;
    } catch (e) {
      throw StorageException('Failed to upload logo: ${e.toString()}');
    }
  }
}
