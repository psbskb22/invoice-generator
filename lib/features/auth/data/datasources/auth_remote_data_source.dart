import 'package:just_firebase/just_firebase.dart';

import '../../../../core/error/exceptions.dart';
import '../models/user_model.dart';

abstract class AuthRemoteDataSource {
  Future<UserModel> signInWithEmailAndPassword({
    required String email,
    required String password,
  });

  Future<UserModel> signUpWithEmailAndPassword({
    required String email,
    required String password,
    String? displayName,
  });

  Future<UserModel> signInWithGoogle();

  Future<void> signOut();

  Future<UserModel?> getCurrentUser();

  Future<void> resetPassword(String email);
}

class AuthRemoteDataSourceImpl implements AuthRemoteDataSource {
  final JustFirebaseAuth auth;
  final JustFirestore firestore;

  AuthRemoteDataSourceImpl({required this.auth, required this.firestore});

  @override
  Future<UserModel> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    final user = _userOrThrow(await auth.signInWithEmail(email, password));
    return UserModel.fromJustUser(user);
  }

  @override
  Future<UserModel> signUpWithEmailAndPassword({
    required String email,
    required String password,
    String? displayName,
  }) async {
    final user = _userOrThrow(
      await auth.signUpWithEmail(email, password, displayName: displayName),
    );
    final userModel = UserModel.fromJustUser(user);

    // Save user to Firestore
    final error = await firestore.setDocument(
      'users/${user.uid}',
      userModel.toJson(),
    );
    if (error != null) throw AuthException(error.message);

    return userModel;
  }

  @override
  Future<UserModel> signInWithGoogle() async {
    final user = _userOrThrow(await auth.signInWithGoogle());
    final userModel = UserModel.fromJustUser(user);

    // Check if user exists in Firestore, if not create
    final path = 'users/${user.uid}';
    switch (await firestore.getDocument(path, forceRefresh: true)) {
      case FirestoreSuccess(value: null):
        final error = await firestore.setDocument(path, userModel.toJson());
        if (error != null) throw AuthException(error.message);
      case FirestoreSuccess():
        break;
      case FirestoreFailure(:final error):
        throw AuthException(error.message);
    }

    return userModel;
  }

  @override
  Future<void> signOut() => auth.signOut();

  @override
  Future<UserModel?> getCurrentUser() async {
    final user = await auth.confirmedUser();
    return user == null ? null : UserModel.fromJustUser(user);
  }

  @override
  Future<void> resetPassword(String email) async {
    final error = await auth.sendPasswordResetEmail(email);
    if (error != null) throw AuthException(error.message);
  }

  JustFirebaseUser _userOrThrow(AuthResult result) {
    return switch (result) {
      AuthSuccess(:final user) => user,
      AuthFailure(:final error) => throw AuthException(error.message),
    };
  }
}
