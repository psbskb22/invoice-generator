import 'package:dartz/dartz.dart';
import 'package:just_signals/just_signals.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../../domain/entities/user_entity.dart';
import '../../domain/usecases/get_current_user.dart';
import '../../domain/usecases/reset_password.dart';
import '../../domain/usecases/sign_in_with_email_and_password.dart';
import '../../domain/usecases/sign_in_with_google.dart';
import '../../domain/usecases/sign_out.dart';
import '../../domain/usecases/sign_up_with_email_and_password.dart';
import 'auth_state.dart';

/// Runs the auth use cases and exposes the session as a reactive [state].
class AuthController {
  final SignInWithEmailAndPassword _signInWithEmailAndPassword;
  final SignUpWithEmailAndPassword _signUpWithEmailAndPassword;
  final SignInWithGoogle _signInWithGoogle;
  final SignOut _signOut;
  final GetCurrentUser _getCurrentUser;
  final ResetPassword _resetPassword;

  AuthController({
    required this._signInWithEmailAndPassword,
    required this._signUpWithEmailAndPassword,
    required this._signInWithGoogle,
    required this._signOut,
    required this._getCurrentUser,
    required this._resetPassword,
    required this.googleSignInAvailable,
  });

  /// Whether this platform offers Google sign-in.
  final bool googleSignInAvailable;

  final Signal<AuthState> state = Signal(
    const AuthInitial(),
    debugLabel: 'auth.state',
  );

  Future<void> signInWithEmail({
    required String email,
    required String password,
  }) {
    return _authenticate(
      () => _signInWithEmailAndPassword(
        SignInParams(email: email, password: password),
      ),
    );
  }

  Future<void> signUpWithEmail({
    required String email,
    required String password,
    String? displayName,
  }) {
    return _authenticate(
      () => _signUpWithEmailAndPassword(
        SignUpParams(
          email: email,
          password: password,
          displayName: displayName,
        ),
      ),
    );
  }

  Future<void> signInWithGoogle() {
    return _authenticate(() => _signInWithGoogle(NoParams()));
  }

  Future<void> signOut() async {
    state.value = const AuthLoading();

    final result = await _signOut(NoParams());

    state.value = result.fold(
      (failure) => AuthError(failure.message),
      (_) => const Unauthenticated(),
    );
  }

  /// Sends a password-reset email. Returns the error message, or `null` on
  /// success. Leaves [state] untouched: the user is still signed out.
  Future<String?> resetPassword(String email) async {
    final result = await _resetPassword(ResetPasswordParams(email));
    return result.fold((failure) => failure.message, (_) => null);
  }

  Future<void> checkAuthStatus() async {
    state.value = const AuthLoading();

    final result = await _getCurrentUser(NoParams());

    state.value = result.fold(
      (failure) => const Unauthenticated(),
      (user) => user != null ? Authenticated(user) : const Unauthenticated(),
    );
  }

  Future<void> _authenticate(
    Future<Either<Failure, UserEntity>> Function() request,
  ) async {
    state.value = const AuthLoading();

    final result = await request();

    state.value = result.fold(
      (failure) => AuthError(failure.message),
      (user) => Authenticated(user),
    );
  }

  void dispose() => state.dispose();
}
