import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import '../../../../core/error/exceptions.dart';
import '../models/company_model.dart';

abstract class CompanyLocalDataSource {
  Future<CompanyModel?> getCachedCompany();
  Future<void> cacheCompany(CompanyModel company);
  Future<void> clearCachedCompany();
}

class CompanyLocalDataSourceImpl implements CompanyLocalDataSource {
  final SharedPreferences sharedPreferences;
  static const String cachedCompanyKey = 'CACHED_COMPANY';

  CompanyLocalDataSourceImpl({required this.sharedPreferences});

  @override
  Future<CompanyModel?> getCachedCompany() async {
    try {
      final jsonString = sharedPreferences.getString(cachedCompanyKey);
      if (jsonString == null) return null;

      return CompanyModel.fromJson(json.decode(jsonString));
    } catch (e) {
      throw CacheException('Failed to get cached company');
    }
  }

  @override
  Future<void> cacheCompany(CompanyModel company) async {
    try {
      await sharedPreferences.setString(
        cachedCompanyKey,
        json.encode(company.toJson()),
      );
    } catch (e) {
      throw CacheException('Failed to cache company');
    }
  }

  @override
  Future<void> clearCachedCompany() async {
    try {
      await sharedPreferences.remove(cachedCompanyKey);
    } catch (e) {
      throw CacheException('Failed to clear cached company');
    }
  }
}
