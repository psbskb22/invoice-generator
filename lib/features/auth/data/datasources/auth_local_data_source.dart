import 'package:just_storage/just_storage.dart';

import '../../../../core/error/exceptions.dart';
import '../models/user_model.dart';

abstract class AuthLocalDataSource {
  Future<UserModel?> getCachedUser();
  Future<void> cacheUser(UserModel user);
  Future<void> clearCachedUser();
}

class AuthLocalDataSourceImpl implements AuthLocalDataSource {
  final JustSecureStorage storage;
  static const String cachedUserKey = 'CACHED_USER';

  AuthLocalDataSourceImpl({required this.storage});

  @override
  Future<UserModel?> getCachedUser() async {
    try {
      return await storage.readJson(cachedUserKey, UserModel.fromJson);
    } catch (e) {
      throw CacheException('Failed to get cached user');
    }
  }

  @override
  Future<void> cacheUser(UserModel user) async {
    try {
      await storage.writeJson(cachedUserKey, user, (u) => u.toJson());
    } catch (e) {
      throw CacheException('Failed to cache user');
    }
  }

  @override
  Future<void> clearCachedUser() async {
    try {
      await storage.delete(cachedUserKey);
    } catch (e) {
      throw CacheException('Failed to clear cached user');
    }
  }
}
