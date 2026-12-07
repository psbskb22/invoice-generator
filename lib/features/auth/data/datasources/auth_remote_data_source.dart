import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb;

import '../../../../core/auth/google_auth.dart';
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

/// [AuthRemoteDataSource] over Firebase Auth, with the user's profile at
/// `users/{uid}` in Firestore. Every failure is an [AuthException] with a
/// message that is safe to show.
class AuthRemoteDataSourceImpl implements AuthRemoteDataSource {
  final fb.FirebaseAuth auth;
  final FirebaseFirestore firestore;
  final GoogleAuth google;

  AuthRemoteDataSourceImpl({
    required this.auth,
    required this.firestore,
    required this.google,
  });

  @override
  Future<UserModel> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) => _guard(() async {
    final credential = await auth.signInWithEmailAndPassword(
      email: email,
      password: password,
    );
    return UserModel.fromFirebaseUser(credential.user!);
  });

  @override
  Future<UserModel> signUpWithEmailAndPassword({
    required String email,
    required String password,
    String? displayName,
  }) => _guard(() async {
    final credential = await auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
    if (displayName != null) {
      await credential.user!.updateDisplayName(displayName);
      await credential.user!.reload();
    }
    final userModel = UserModel.fromFirebaseUser(
      auth.currentUser ?? credential.user!,
    );
    await _profile(userModel.id).set(userModel.toJson());
    return userModel;
  });

  @override
  Future<UserModel> signInWithGoogle() => _guard(() async {
    final credential = await google.signIn();
    final userModel = UserModel.fromFirebaseUser(credential.user!);

    // First Google sign-in: create the profile.
    final profile = _profile(userModel.id);
    if (!(await profile.get()).exists) {
      await profile.set(userModel.toJson());
    }
    return userModel;
  });

  @override
  Future<void> signOut() async {
    await google.signOut();
    await _guard(auth.signOut);
  }

  /// The signed-in user once Firebase has restored the session, which
  /// [fb.FirebaseAuth.currentUser] may not have done yet at startup.
  @override
  Future<UserModel?> getCurrentUser() async {
    final user = await auth.authStateChanges().first;
    return user == null ? null : UserModel.fromFirebaseUser(user);
  }

  @override
  Future<void> resetPassword(String email) =>
      _guard(() => auth.sendPasswordResetEmail(email: email));

  DocumentReference<Map<String, dynamic>> _profile(String uid) =>
      firestore.doc('users/$uid');

  /// Runs [action], turning Firebase errors into [AuthException]s.
  static Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on fb.FirebaseAuthException catch (e) {
      throw AuthException(_authMessage(e.code));
    } on FirebaseException catch (e) {
      throw AuthException(_firestoreMessage(e.code));
    }
  }

  static String _authMessage(String code) => switch (code) {
    'user-not-found' => 'No account found for this email.',
    'wrong-password' || 'invalid-credential' => 'Incorrect email or password.',
    'email-already-in-use' => 'An account with this email already exists.',
    'invalid-email' => 'Please enter a valid email address.',
    'weak-password' => 'Password must be at least 6 characters.',
    'user-disabled' => 'This account has been disabled.',
    'too-many-requests' => 'Too many attempts. Please try again later.',
    'network-request-failed' => 'No internet connection.',
    'requires-recent-login' => 'Please sign in again to continue.',
    'account-exists-with-different-credential' =>
      'An account already exists with a different sign-in method.',
    'popup-closed-by-user' ||
    'cancelled-popup-request' => 'Sign-in was cancelled.',
    _ => 'Authentication failed. Please try again.',
  };

  static String _firestoreMessage(String code) => switch (code) {
    'permission-denied' => 'You do not have permission to access this data.',
    'unavailable' => 'Service temporarily unavailable. Please try again.',
    'deadline-exceeded' => 'Request timed out. Please check your connection.',
    'resource-exhausted' => 'Service limit reached. Please try again later.',
    _ => 'Failed to access data. Please try again.',
  };
}
