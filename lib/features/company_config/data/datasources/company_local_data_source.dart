import 'package:just_storage/just_storage.dart';
import '../../../../core/error/exceptions.dart';
import '../models/company_model.dart';

abstract class CompanyLocalDataSource {
  Future<CompanyModel?> getCachedCompany();
  Future<void> cacheCompany(CompanyModel company);
  Future<void> clearCachedCompany();
}

/// Caches the company in encrypted storage — it holds GST and bank details.
class CompanyLocalDataSourceImpl implements CompanyLocalDataSource {
  final JustSecureStorage storage;
  static const String cachedCompanyKey = 'CACHED_COMPANY';

  CompanyLocalDataSourceImpl({required this.storage});

  @override
  Future<CompanyModel?> getCachedCompany() async {
    try {
      return await storage.readJson(cachedCompanyKey, CompanyModel.fromJson);
    } catch (e) {
      throw CacheException('Failed to get cached company');
    }
  }

  @override
  Future<void> cacheCompany(CompanyModel company) async {
    try {
      await storage.writeJson(cachedCompanyKey, company, (c) => c.toJson());
    } catch (e) {
      throw CacheException('Failed to cache company');
    }
  }

  @override
  Future<void> clearCachedCompany() async {
    try {
      await storage.delete(cachedCompanyKey);
    } catch (e) {
      throw CacheException('Failed to clear cached company');
    }
  }
}
